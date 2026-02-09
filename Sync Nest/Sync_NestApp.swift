import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices

// MARK: - App Entry Point
@main
struct WorkspaceApp: App {
    init() {
        FirebaseApp.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

// MARK: - Models
struct User: Identifiable, Codable {
    @DocumentID var id: String?
    var email: String
    var displayName: String
    var photoURL: String?
    var createdAt: Date
    var settings: UserSettings
    
    init(id: String? = nil, email: String, displayName: String, photoURL: String? = nil, settings: UserSettings = UserSettings()) {
        self.id = id
        self.email = email
        self.displayName = displayName
        self.photoURL = photoURL
        self.createdAt = Date()
        self.settings = settings
    }
}

struct UserSettings: Codable {
    var notifications: Bool = true
    var theme: String = "light"
    var language: String = "en"
}

enum UserRole: String, Codable, CaseIterable, Hashable {
    case owner = "Owner"
    case admin = "Admin"
    case member = "Member"
    case viewer = "Viewer"
}

struct WorkspaceMember: Codable, Identifiable, Hashable {
    var id: String { userId }
    var userId: String
    var email: String
    var displayName: String
    var photoURL: String?
    var role: UserRole
    var addedAt: Date
    
    static func == (lhs: WorkspaceMember, rhs: WorkspaceMember) -> Bool {
        lhs.userId == rhs.userId
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(userId)
    }
}

struct Workspace: Identifiable, Codable {
    @DocumentID var id: String?
    var title: String
    var description: String
    var createdAt: Date
    var createdBy: String
    var members: [WorkspaceMember]
    var urls: [URLItem]
    var todos: [TodoItem]
}

struct Project: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var title: String
    var description: String
    var createdAt: Date
    var createdBy: String
    var workspaceId: String
    var parentProjectId: String?
    var members: [WorkspaceMember]
    var urls: [URLItem]
    var todos: [TodoItem]
}

struct URLItem: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var url: String
    var title: String
    var addedAt: Date
}

struct TodoItem: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var title: String
    var isCompleted: Bool
    var assignedTo: String?
    var assignedToEmail: String?
    var assignedToName: String?
    var createdAt: Date
    var dueDate: Date?
}

struct ShareRequest: Identifiable, Codable {
    @DocumentID var id: String?
    var fromUserId: String
    var fromUserEmail: String
    var fromUserName: String
    var toUserEmail: String
    var itemType: String // "workspace" or "project"
    var itemId: String
    var itemTitle: String
    var workspaceId: String? // For projects, store the workspace they belong to
    var role: UserRole
    var createdAt: Date
    var status: String // "pending", "accepted", "declined"
}

// MARK: - Firebase Manager
class FirebaseManager: ObservableObject {
    static let shared = FirebaseManager()
    
    @Published var currentUser: FirebaseAuth.User?
    @Published var userProfile: User?
    @Published var workspaces: [Workspace] = []
    @Published var allProjects: [Project] = []
    @Published var shareRequests: [ShareRequest] = []
    
    private var db = Firestore.firestore()
    private var listeners: [ListenerRegistration] = []
    
    init() {
        currentUser = Auth.auth().currentUser
        setupListeners()
    }
    
    func signUp(email: String, password: String, displayName: String, completion: @escaping (Error?) -> Void) {
        Auth.auth().createUser(withEmail: email, password: password) { result, error in
            if let error = error {
                completion(error)
                return
            }
            
            guard let userId = result?.user.uid else { return }
            
            let user = User(id: userId, email: email, displayName: displayName)
            
            do {
                try self.db.collection("users").document(userId).setData(from: user)
                self.currentUser = result?.user
                self.setupListeners()
                completion(nil)
            } catch {
                completion(error)
            }
        }
    }
    
    func signIn(email: String, password: String, completion: @escaping (Error?) -> Void) {
        Auth.auth().signIn(withEmail: email, password: password) { result, error in
            if let error = error {
                completion(error)
                return
            }
            self.currentUser = result?.user
            self.setupListeners()
            completion(nil)
        }
    }
    
    func signInWithGoogle(completion: @escaping (Error?) -> Void) {
        guard let clientID = FirebaseApp.app()?.options.clientID else { return }
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            return
        }
        
        GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController) { result, error in
            if let error = error {
                completion(error)
                return
            }
            
            guard let user = result?.user,
                  let idToken = user.idToken?.tokenString else {
                completion(NSError(domain: "GoogleSignIn", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to get ID token"]))
                return
            }
            
            let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: user.accessToken.tokenString)
            
            Auth.auth().signIn(with: credential) { authResult, error in
                if let error = error {
                    completion(error)
                    return
                }
                
                guard let userId = authResult?.user.uid,
                      let email = authResult?.user.email else { return }
                
                let displayName = authResult?.user.displayName ?? email.components(separatedBy: "@").first ?? "User"
                let photoURL = authResult?.user.photoURL?.absoluteString
                
                self.db.collection("users").document(userId).getDocument { document, error in
                    if document?.exists == false {
                        let newUser = User(id: userId, email: email, displayName: displayName, photoURL: photoURL)
                        do {
                            try self.db.collection("users").document(userId).setData(from: newUser)
                        } catch {
                            print("Error creating user: \(error)")
                        }
                    } else {
                        // Update existing user with latest photo URL
                        self.db.collection("users").document(userId).updateData([
                            "photoURL": photoURL ?? "",
                            "displayName": displayName
                        ])
                    }
                    
                    self.currentUser = authResult?.user
                    self.setupListeners()
                    completion(nil)
                }
            }
        }
    }
    
    func signOut() {
        try? Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
        currentUser = nil
        userProfile = nil
        workspaces = []
        allProjects = []
        listeners.forEach { $0.remove() }
        listeners.removeAll()
    }
    
    private func setupListeners() {
        guard let userId = currentUser?.uid else { return }
        
        // User profile listener
        let userListener = db.collection("users").document(userId).addSnapshotListener { snapshot, error in
            guard let data = snapshot else { return }
            self.userProfile = try? data.data(as: User.self)
        }
        listeners.append(userListener)
        
        // Workspaces listener
        let workspaceListener = db.collection("workspaces")
            .addSnapshotListener { snapshot, error in
                guard let documents = snapshot?.documents else { return }
                let allWorkspaces = documents.compactMap { try? $0.data(as: Workspace.self) }
                self.workspaces = allWorkspaces.filter { workspace in
                    workspace.members.contains(where: { $0.userId == userId })
                }
            }
        listeners.append(workspaceListener)
        
        // All projects listener
        let projectListener = db.collection("projects")
            .addSnapshotListener { snapshot, error in
                guard let documents = snapshot?.documents else { return }
                let allProjects = documents.compactMap { try? $0.data(as: Project.self) }
                self.allProjects = allProjects.filter { project in
                    project.members.contains(where: { $0.userId == userId })
                }
            }
        listeners.append(projectListener)
        
        // Share requests listener
        let shareListener = db.collection("shareRequests")
            .whereField("toUserEmail", isEqualTo: currentUser?.email ?? "")
            .whereField("status", isEqualTo: "pending")
            .addSnapshotListener { snapshot, error in
                guard let documents = snapshot?.documents else { return }
                self.shareRequests = documents.compactMap { try? $0.data(as: ShareRequest.self) }
            }
        listeners.append(shareListener)
    }
    
    func getProjects(forWorkspace workspaceId: String) -> [Project] {
        return allProjects.filter { $0.workspaceId == workspaceId }
    }
    
    func getSubProjects(forProject projectId: String) -> [Project] {
        return allProjects.filter { $0.parentProjectId == projectId }
    }
    
    // Get only top-level projects (no parent) that user has access to
    func getTopLevelProjects() -> [Project] {
        return allProjects.filter { $0.parentProjectId == nil }
    }
    
    // Check if user owns the workspace/project
    func isOwner(of workspace: Workspace) -> Bool {
        guard let userId = currentUser?.uid else { return false }
        return workspace.createdBy == userId
    }
    
    func isOwner(of project: Project) -> Bool {
        guard let userId = currentUser?.uid else { return false }
        return project.createdBy == userId
    }
    
    func getUserRole(in workspace: Workspace) -> UserRole? {
        guard let userId = currentUser?.uid else { return nil }
        return workspace.members.first(where: { $0.userId == userId })?.role
    }
    
    func getUserRole(in project: Project) -> UserRole? {
        guard let userId = currentUser?.uid else { return nil }
        return project.members.first(where: { $0.userId == userId })?.role
    }
    
    // Delete workspace
    func deleteWorkspace(_ workspace: Workspace, completion: @escaping (Error?) -> Void) {
        guard let workspaceId = workspace.id else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid workspace ID"]))
            return
        }
        
        // First, delete all projects in this workspace
        let projectsToDelete = getProjects(forWorkspace: workspaceId)
        let group = DispatchGroup()
        var deleteError: Error?
        
        for project in projectsToDelete {
            if let projectId = project.id {
                group.enter()
                db.collection("projects").document(projectId).delete { error in
                    if let error = error {
                        deleteError = error
                    }
                    group.leave()
                }
            }
        }
        
        group.notify(queue: .main) {
            if let error = deleteError {
                completion(error)
                return
            }
            
            // Delete the workspace
            self.db.collection("workspaces").document(workspaceId).delete { error in
                completion(error)
            }
        }
    }
    
    // Delete project and all sub-projects recursively
    func deleteProject(_ project: Project, completion: @escaping (Error?) -> Void) {
        guard let projectId = project.id else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid project ID"]))
            return
        }
        
        // First, delete all sub-projects recursively
        let subProjects = getSubProjects(forProject: projectId)
        let group = DispatchGroup()
        var deleteError: Error?
        
        for subProject in subProjects {
            group.enter()
            deleteProject(subProject) { error in
                if let error = error {
                    deleteError = error
                }
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            if let error = deleteError {
                completion(error)
                return
            }
            
            // Delete the project itself
            self.db.collection("projects").document(projectId).delete { error in
                completion(error)
            }
        }
    }
    
    func createWorkspace(title: String, description: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUser?.uid,
              let email = currentUser?.email else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"]))
            return
        }
        
        // Wait for user profile to load
        if userProfile == nil {
            db.collection("users").document(userId).getDocument { document, error in
                if let error = error {
                    completion(error)
                    return
                }
                
                if let userData = try? document?.data(as: User.self) {
                    self.userProfile = userData
                    self.createWorkspaceWithProfile(title: title, description: description, completion: completion)
                } else {
                    // Create a default profile if none exists
                    let defaultProfile = User(id: userId, email: email, displayName: email.components(separatedBy: "@").first ?? "User")
                    do {
                        try self.db.collection("users").document(userId).setData(from: defaultProfile)
                        self.userProfile = defaultProfile
                        self.createWorkspaceWithProfile(title: title, description: description, completion: completion)
                    } catch {
                        completion(error)
                    }
                }
            }
        } else {
            createWorkspaceWithProfile(title: title, description: description, completion: completion)
        }
    }
    
    private func createWorkspaceWithProfile(title: String, description: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUser?.uid,
              let email = currentUser?.email,
              let profile = userProfile else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "User profile not found"]))
            return
        }
        
        let member = WorkspaceMember(
            userId: userId,
            email: email,
            displayName: profile.displayName,
            photoURL: profile.photoURL,
            role: .owner,
            addedAt: Date()
        )
        
        let workspace = Workspace(
            title: title,
            description: description,
            createdAt: Date(),
            createdBy: userId,
            members: [member],
            urls: [],
            todos: []
        )
        
        do {
            let _ = try db.collection("workspaces").addDocument(from: workspace)
            completion(nil)
        } catch {
            completion(error)
        }
    }
    
    func createProject(title: String, description: String, workspaceId: String, parentProjectId: String? = nil, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUser?.uid,
              let email = currentUser?.email,
              let profile = userProfile else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"]))
            return
        }
        
        // If this is a sub-project, inherit members from parent project
        if let parentId = parentProjectId {
            db.collection("projects").document(parentId).getDocument { document, error in
                guard let parentProject = try? document?.data(as: Project.self) else {
                    completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to load parent project"]))
                    return
                }
                
                // Inherit all members from parent, but make current user the owner
                var inheritedMembers = parentProject.members.filter { $0.userId != userId }
                
                let ownerMember = WorkspaceMember(
                    userId: userId,
                    email: email,
                    displayName: profile.displayName,
                    photoURL: profile.photoURL,
                    role: .owner,
                    addedAt: Date()
                )
                
                inheritedMembers.insert(ownerMember, at: 0)
                
                let project = Project(
                    title: title,
                    description: description,
                    createdAt: Date(),
                    createdBy: userId,
                    workspaceId: workspaceId,
                    parentProjectId: parentProjectId,
                    members: inheritedMembers,
                    urls: [],
                    todos: []
                )
                
                do {
                    let _ = try self.db.collection("projects").addDocument(from: project)
                    print("Created sub-project '\(title)' with \(inheritedMembers.count) inherited members")
                    completion(nil)
                } catch {
                    completion(error)
                }
            }
        } else {
            // Top-level project - only add current user as owner
            let member = WorkspaceMember(
                userId: userId,
                email: email,
                displayName: profile.displayName,
                photoURL: profile.photoURL,
                role: .owner,
                addedAt: Date()
            )
            
            let project = Project(
                title: title,
                description: description,
                createdAt: Date(),
                createdBy: userId,
                workspaceId: workspaceId,
                parentProjectId: parentProjectId,
                members: [member],
                urls: [],
                todos: []
            )
            
            do {
                let _ = try db.collection("projects").addDocument(from: project)
                completion(nil)
            } catch {
                completion(error)
            }
        }
    }
    
    func updateWorkspace(_ workspace: Workspace) {
        guard let id = workspace.id else { return }
        do {
            try db.collection("workspaces").document(id).setData(from: workspace)
            
            // Sync members to all projects in this workspace
            syncWorkspaceMembersToProjects(workspaceId: id, members: workspace.members)
        } catch {
            print("Error updating workspace: \(error)")
        }
    }
    
    // Sync workspace members to all top-level projects
    private func syncWorkspaceMembersToProjects(workspaceId: String, members: [WorkspaceMember]) {
        db.collection("projects")
            .whereField("workspaceId", isEqualTo: workspaceId)
            .whereField("parentProjectId", isEqualTo: NSNull())
            .getDocuments { snapshot, error in
                guard let documents = snapshot?.documents else { return }
                
                let topLevelProjects = documents.compactMap { try? $0.data(as: Project.self) }
                
                for var project in topLevelProjects {
                    guard let projectId = project.id else { continue }
                    
                    // Merge members from workspace
                    var updatedMembers = project.members
                    
                    for workspaceMember in members {
                        if !updatedMembers.contains(where: { $0.userId == workspaceMember.userId }) {
                            updatedMembers.append(workspaceMember)
                            print("Adding workspace member \(workspaceMember.displayName) to project: \(project.title)")
                        }
                    }
                    
                    project.members = updatedMembers
                    self.updateProject(project) // This will cascade to sub-projects
                }
            }
    }
    
    func updateProject(_ project: Project) {
        guard let id = project.id else { return }
        do {
            try db.collection("projects").document(id).setData(from: project)
            
            // After updating, sync members to all sub-projects
            syncMembersToSubProjects(projectId: id, members: project.members)
        } catch {
            print("Error updating project: \(error)")
        }
    }
    
    // Sync members from parent project to all sub-projects recursively
    private func syncMembersToSubProjects(projectId: String, members: [WorkspaceMember]) {
        db.collection("projects")
            .whereField("parentProjectId", isEqualTo: projectId)
            .getDocuments { snapshot, error in
                guard let documents = snapshot?.documents else { return }
                
                let subProjects = documents.compactMap { try? $0.data(as: Project.self) }
                
                for var subProject in subProjects {
                    guard let subProjectId = subProject.id else { continue }
                    
                    // Merge members: keep existing members, add new ones from parent
                    var updatedMembers = subProject.members
                    
                    for parentMember in members {
                        // If member not in sub-project, add them
                        if !updatedMembers.contains(where: { $0.userId == parentMember.userId }) {
                            updatedMembers.append(parentMember)
                            print("Adding member \(parentMember.displayName) to sub-project: \(subProject.title)")
                        } else {
                            // Update existing member's role if it changed
                            if let index = updatedMembers.firstIndex(where: { $0.userId == parentMember.userId }) {
                                // Keep the role from parent unless user is owner of sub-project
                                if updatedMembers[index].role != .owner {
                                    updatedMembers[index].role = parentMember.role
                                }
                            }
                        }
                    }
                    
                    // Remove members that were removed from parent (except owners)
                    let parentUserIds = members.map { $0.userId }
                    updatedMembers = updatedMembers.filter { member in
                        member.role == .owner || parentUserIds.contains(member.userId)
                    }
                    
                    subProject.members = updatedMembers
                    
                    // Update the sub-project
                    do {
                        try self.db.collection("projects").document(subProjectId).setData(from: subProject)
                        
                        // Recursively sync to nested sub-projects
                        self.syncMembersToSubProjects(projectId: subProjectId, members: updatedMembers)
                    } catch {
                        print("Error syncing members to sub-project: \(error)")
                    }
                }
            }
    }
    
    // Add a new member to a project and all its sub-projects
    func addMemberToProject(_ project: Project, member: WorkspaceMember, completion: @escaping (Error?) -> Void) {
        guard let projectId = project.id else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid project ID"]))
            return
        }
        
        var updatedProject = project
        
        // Check if member already exists
        if updatedProject.members.contains(where: { $0.userId == member.userId }) {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Member already exists"]))
            return
        }
        
        updatedProject.members.append(member)
        updateProject(updatedProject)
        completion(nil)
    }
    
    // Remove a member from a project and all its sub-projects
    func removeMemberFromProject(_ project: Project, userId: String, completion: @escaping (Error?) -> Void) {
        guard let projectId = project.id else {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid project ID"]))
            return
        }
        
        var updatedProject = project
        
        // Don't allow removing the owner
        if let member = updatedProject.members.first(where: { $0.userId == userId }), member.role == .owner {
            completion(NSError(domain: "Firebase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Cannot remove project owner"]))
            return
        }
        
        updatedProject.members.removeAll { $0.userId == userId }
        updateProject(updatedProject)
        completion(nil)
    }
    
    func sendShareRequest(itemType: String, itemId: String, itemTitle: String, workspaceId: String?, toEmail: String, role: UserRole) {
        guard let userId = currentUser?.uid,
              let email = currentUser?.email,
              let profile = userProfile else { return }
        
        let request = ShareRequest(
            fromUserId: userId,
            fromUserEmail: email,
            fromUserName: profile.displayName,
            toUserEmail: toEmail,
            itemType: itemType,
            itemId: itemId,
            itemTitle: itemTitle,
            workspaceId: workspaceId,
            role: role,
            createdAt: Date(),
            status: "pending"
        )
        
        do {
            try db.collection("shareRequests").addDocument(from: request)
        } catch {
            print("Error sending share request: \(error)")
        }
    }
    
    func acceptShareRequest(_ request: ShareRequest) {
        guard let requestId = request.id,
              let userId = currentUser?.uid,
              let email = currentUser?.email,
              let profile = userProfile else { return }
        
        let member = WorkspaceMember(
            userId: userId,
            email: email,
            displayName: profile.displayName,
            photoURL: profile.photoURL,
            role: request.role,
            addedAt: Date()
        )
        
        if request.itemType == "workspace" {
            db.collection("workspaces").document(request.itemId).getDocument { document, error in
                guard var workspace = try? document?.data(as: Workspace.self) else { return }
                if !workspace.members.contains(where: { $0.userId == userId }) {
                    workspace.members.append(member)
                    self.updateWorkspace(workspace)
                }
            }
        } else if request.itemType == "project" {
            // When accepting a project, add user to the project AND all its sub-projects
            self.addUserToProjectAndSubProjects(projectId: request.itemId, member: member)
        }
        
        db.collection("shareRequests").document(requestId).updateData(["status": "accepted"])
    }
    
    // Helper to add user to project and all sub-projects recursively
    private func addUserToProjectAndSubProjects(projectId: String, member: WorkspaceMember) {
        db.collection("projects").document(projectId).getDocument { document, error in
            guard var project = try? document?.data(as: Project.self) else {
                print("Failed to load project: \(projectId)")
                return
            }
            
            // Add member to this project if not already added
            if !project.members.contains(where: { $0.userId == member.userId }) {
                project.members.append(member)
                self.updateProject(project)
                print("Added user to project: \(project.title)")
            }
            
            // Get all sub-projects from Firebase (not from cache) to ensure we get the latest
            self.db.collection("projects")
                .whereField("parentProjectId", isEqualTo: projectId)
                .getDocuments { snapshot, error in
                    guard let documents = snapshot?.documents else {
                        print("No sub-projects found for: \(project.title)")
                        return
                    }
                    
                    let subProjects = documents.compactMap { try? $0.data(as: Project.self) }
                    print("Found \(subProjects.count) sub-projects for: \(project.title)")
                    
                    for subProject in subProjects {
                        if let subProjectId = subProject.id {
                            // Recursively add to sub-projects
                            self.addUserToProjectAndSubProjects(projectId: subProjectId, member: member)
                        }
                    }
                }
        }
    }
    
    func declineShareRequest(_ request: ShareRequest) {
        guard let requestId = request.id else { return }
        db.collection("shareRequests").document(requestId).updateData(["status": "declined"])
    }
}

// MARK: - Main Content View
struct ContentView: View {
    @StateObject private var firebase = FirebaseManager.shared
    
    var body: some View {
        Group {
            if firebase.currentUser != nil {
                MainView()
            } else {
                AuthView()
            }
        }
        .environmentObject(firebase)
    }
}

// MARK: - Auth View
struct AuthView: View {
    @EnvironmentObject var firebase: FirebaseManager
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var isSignUp = false
    @State private var errorMessage = ""
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Spacer()
                
                Image(systemName: "folder.badge.gearshape")
                    .font(.system(size: 80))
                    .foregroundColor(.blue)
                
                Text(isSignUp ? "Create Account" : "Welcome Back")
                    .font(.largeTitle)
                    .bold()
                
                VStack(spacing: 15) {
                    if isSignUp {
                        TextField("Display Name", text: $displayName)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .autocapitalization(.words)
                            .padding(.horizontal)
                    }
                    
                    TextField("Email", text: $email)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                        .padding(.horizontal)
                    
                    SecureField("Password", text: $password)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .padding(.horizontal)
                    
                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                            .padding(.horizontal)
                    }
                    
                    Button(action: authenticate) {
                        if isLoading {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .frame(maxWidth: .infinity)
                        } else {
                            Text(isSignUp ? "Sign Up" : "Sign In")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                    .padding(.horizontal)
                    .disabled(isLoading)
                    
                    HStack {
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.gray.opacity(0.3))
                        Text("OR")
                            .foregroundColor(.gray)
                            .font(.caption)
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.gray.opacity(0.3))
                    }
                    .padding(.horizontal)
                    
                    Button(action: signInWithGoogle) {
                        HStack {
                            Image(systemName: "globe")
                            Text("Continue with Google")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.white)
                        .foregroundColor(.black)
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .padding(.horizontal)
                    .disabled(isLoading)
                    
                    Button(action: { isSignUp.toggle() }) {
                        Text(isSignUp ? "Already have an account? Sign In" : "Don't have an account? Sign Up")
                            .foregroundColor(.blue)
                    }
                    .padding(.top, 10)
                }
                
                Spacer()
            }
            .padding()
        }
    }
    
    private func authenticate() {
        errorMessage = ""
        isLoading = true
        
        if isSignUp {
            firebase.signUp(email: email, password: password, displayName: displayName) { error in
                isLoading = false
                if let error = error {
                    errorMessage = error.localizedDescription
                }
            }
        } else {
            firebase.signIn(email: email, password: password) { error in
                isLoading = false
                if let error = error {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    private func signInWithGoogle() {
        errorMessage = ""
        isLoading = true
        
        firebase.signInWithGoogle { error in
            isLoading = false
            if let error = error {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Main View
struct MainView: View {
    @EnvironmentObject var firebase: FirebaseManager
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            WorkspacesListView()
                .tabItem {
                    Label("Workspaces", systemImage: "folder.fill")
                }
                .tag(0)
            
            AllProjectsView()
                .tabItem {
                    Label("Projects", systemImage: "doc.fill")
                }
                .tag(1)
            
            ShareRequestsView()
                .tabItem {
                    Label("Requests", systemImage: "envelope.fill")
                }
                .badge(firebase.shareRequests.count)
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
        }
    }
}

// MARK: - Workspaces List View
struct WorkspacesListView: View {
    @EnvironmentObject var firebase: FirebaseManager
    @State private var showingCreateWorkspace = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var workspaceToDelete: Workspace?
    @State private var showingDeleteConfirmation = false
    
    var body: some View {
        NavigationView {
            List {
                if firebase.workspaces.isEmpty {
                    Text("No workspaces yet. Create one to get started!")
                        .foregroundColor(.gray)
                        .italic()
                } else {
                    ForEach(firebase.workspaces) { workspace in
                        NavigationLink(destination: WorkspaceDetailView(workspace: workspace)) {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(workspace.title)
                                        .font(.headline)
                                    
                                    if !firebase.isOwner(of: workspace) {
                                        Text("(Shared)")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                                
                                Text(workspace.description)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                Text("\(firebase.getProjects(forWorkspace: workspace.id ?? "").count) projects")
                                    .font(.caption2)
                                    .foregroundColor(.blue)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if firebase.isOwner(of: workspace) {
                                Button(role: .destructive) {
                                    workspaceToDelete = workspace
                                    showingDeleteConfirmation = true
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Workspaces")
            .toolbar {
                Button(action: { showingCreateWorkspace = true }) {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingCreateWorkspace) {
                CreateWorkspaceView(onError: { error in
                    errorMessage = error
                    showingError = true
                })
            }
            .alert("Delete Workspace?", isPresented: $showingDeleteConfirmation) {
                Button("Cancel", role: .cancel) {
                    workspaceToDelete = nil
                }
                Button("Delete", role: .destructive) {
                    if let workspace = workspaceToDelete {
                        firebase.deleteWorkspace(workspace) { error in
                            if let error = error {
                                errorMessage = error.localizedDescription
                                showingError = true
                            }
                            workspaceToDelete = nil
                        }
                    }
                }
            } message: {
                if let workspace = workspaceToDelete {
                    Text("Are you sure you want to delete '\(workspace.title)' and all its projects? This action cannot be undone.")
                }
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
    }
}

// MARK: - All Projects View
struct AllProjectsView: View {
    @EnvironmentObject var firebase: FirebaseManager
    
    // Show only top-level projects (no parent)
    var topLevelProjects: [Project] {
        firebase.getTopLevelProjects()
    }
    
    // Group projects by ownership
    var ownedProjects: [Project] {
        topLevelProjects.filter { firebase.isOwner(of: $0) }
    }
    
    var sharedProjects: [Project] {
        topLevelProjects.filter { !firebase.isOwner(of: $0) }
    }
    
    var body: some View {
        NavigationView {
            List {
                if topLevelProjects.isEmpty {
                    Text("No projects yet. Create a workspace first!")
                        .foregroundColor(.gray)
                        .italic()
                } else {
                    if !ownedProjects.isEmpty {
                        Section("My Projects") {
                            ForEach(ownedProjects) { project in
                                ProjectListRow(project: project)
                            }
                        }
                    }
                    
                    if !sharedProjects.isEmpty {
                        Section("Shared With Me") {
                            ForEach(sharedProjects) { project in
                                ProjectListRow(project: project, isShared: true)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Projects")
        }
    }
}

struct ProjectListRow: View {
    @EnvironmentObject var firebase: FirebaseManager
    let project: Project
    var isShared: Bool = false
    
    var subProjectCount: Int {
        firebase.getSubProjects(forProject: project.id ?? "").count
    }
    
    var owner: WorkspaceMember? {
        project.members.first(where: { $0.role == .owner })
    }
    
    var body: some View {
        NavigationLink(destination: ProjectDetailView(project: project)) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(project.title)
                        .font(.headline)
                    
                    if isShared, let owner = owner {
                        Text("(by \(owner.displayName))")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }
                
                Text(project.description)
                    .font(.caption)
                    .foregroundColor(.gray)
                
                HStack {
                    if let workspace = firebase.workspaces.first(where: { $0.id == project.workspaceId }) {
                        Text("Workspace: \(workspace.title)")
                            .font(.caption2)
                            .foregroundColor(.blue)
                    }
                    
                    if subProjectCount > 0 {
                        Text("• \(subProjectCount) sub-project\(subProjectCount == 1 ? "" : "s")")
                            .font(.caption2)
                            .foregroundColor(.green)
                    }
                }
            }
        }
    }
}

// MARK: - Workspace Detail View
struct WorkspaceDetailView: View {
    @EnvironmentObject var firebase: FirebaseManager
    @State private var workspace: Workspace
    @State private var showingShare = false
    @State private var showingAddURL = false
    @State private var showingAddTodo = false
    @State private var showingCreateProject = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var showingDeleteConfirmation = false
    @Environment(\.dismiss) var dismiss
    
    init(workspace: Workspace) {
        _workspace = State(initialValue: workspace)
    }
    
    var projects: [Project] {
        firebase.getProjects(forWorkspace: workspace.id ?? "").filter { $0.parentProjectId == nil }
    }
    
    var isOwner: Bool {
        firebase.isOwner(of: workspace)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(workspace.title)
                            .font(.title)
                            .bold()
                        
                        if !isOwner {
                            Text("(Shared)")
                                .font(.caption)
                                .foregroundColor(.orange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.2))
                                .cornerRadius(4)
                        }
                    }
                    
                    Text(workspace.description)
                        .foregroundColor(.gray)
                    
                    Text("Created: \(workspace.createdAt, style: .date)")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                .padding()
                
                // URLs Section
                URLsSection(urls: workspace.urls, onAdd: { showingAddURL = true }, onUpdate: updateURLs)
                
                // Todos Section
                TodosSection(todos: workspace.todos, members: workspace.members, onAdd: { showingAddTodo = true }, onUpdate: updateTodos)
                
                // Members Section
                MembersSection(
                    members: workspace.members,
                    canManageMembers: isOwner,
                    onAddMember: { showingShare = true },
                    onRemoveMember: { userId in
                        workspace.members.removeAll { $0.userId == userId }
                        firebase.updateWorkspace(workspace)
                    }
                )
                
                // Projects Section
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Projects")
                            .font(.headline)
                        Spacer()
                        Button(action: { showingCreateProject = true }) {
                            Image(systemName: "plus.circle.fill")
                        }
                    }
                    .padding(.horizontal)
                    
                    if projects.isEmpty {
                        Text("No projects yet")
                            .foregroundColor(.gray)
                            .italic()
                            .padding()
                    } else {
                        ForEach(projects) { project in
                            NavigationLink(destination: ProjectDetailView(project: project)) {
                                ProjectRowView(project: project)
                            }
                        }
                    }
                }
                
                // Action Buttons
                VStack(spacing: 10) {
                    Button(action: { showingShare = true }) {
                        Label("Share Workspace", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    
                    if isOwner {
                        Button(action: { showingDeleteConfirmation = true }) {
                            Label("Delete Workspace", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                    }
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingShare) {
            ShareView(itemType: "workspace", itemId: workspace.id ?? "", itemTitle: workspace.title, workspaceId: nil)
        }
        .sheet(isPresented: $showingAddURL) {
            AddURLView { url in
                workspace.urls.append(url)
                firebase.updateWorkspace(workspace)
            }
        }
        .sheet(isPresented: $showingAddTodo) {
            AddTodoView(members: workspace.members) { todo in
                workspace.todos.append(todo)
                firebase.updateWorkspace(workspace)
            }
        }
        .sheet(isPresented: $showingCreateProject) {
            CreateProjectView(workspaceId: workspace.id ?? "", parentProjectId: nil, onError: { error in
                errorMessage = error
                showingError = true
            })
        }
        .alert("Delete Workspace?", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                firebase.deleteWorkspace(workspace) { error in
                    if let error = error {
                        errorMessage = error.localizedDescription
                        showingError = true
                    } else {
                        dismiss()
                    }
                }
            }
        } message: {
            Text("Are you sure you want to delete '\(workspace.title)' and all its projects? This action cannot be undone.")
        }
        .alert("Error", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .onAppear {
            refreshWorkspace()
        }
    }
    
    func refreshWorkspace() {
        if let updated = firebase.workspaces.first(where: { $0.id == workspace.id }) {
            workspace = updated
        }
    }
    
    func updateURLs(_ urls: [URLItem]) {
        workspace.urls = urls
        firebase.updateWorkspace(workspace)
    }
    
    func updateTodos(_ todos: [TodoItem]) {
        workspace.todos = todos
        firebase.updateWorkspace(workspace)
    }
}

// MARK: - Project Detail View
struct ProjectDetailView: View {
    @EnvironmentObject var firebase: FirebaseManager
    @State private var project: Project
    @State private var showingShare = false
    @State private var showingAddURL = false
    @State private var showingAddTodo = false
    @State private var showingCreateSubProject = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var showingDeleteConfirmation = false
    @State private var showingRemoveMemberConfirmation = false
    @State private var memberToRemove: String?
    @Environment(\.dismiss) var dismiss
    
    init(project: Project) {
        _project = State(initialValue: project)
    }
    
    var subProjects: [Project] {
        firebase.getSubProjects(forProject: project.id ?? "")
    }
    
    var isOwner: Bool {
        firebase.isOwner(of: project)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(project.title)
                            .font(.title)
                            .bold()
                        
                        if !isOwner {
                            Text("(Shared)")
                                .font(.caption)
                                .foregroundColor(.orange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.2))
                                .cornerRadius(4)
                        }
                    }
                    
                    Text(project.description)
                        .foregroundColor(.gray)
                    
                    Text("Created: \(project.createdAt, style: .date)")
                        .font(.caption)
                        .foregroundColor(.gray)
                    
                    if let owner = project.members.first(where: { $0.role == .owner }) {
                        if !isOwner {
                            Text("Owner: \(owner.displayName)")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                    }
                }
                .padding()
                
                // URLs Section
                URLsSection(urls: project.urls, onAdd: { showingAddURL = true }, onUpdate: updateURLs)
                
                // Todos Section
                TodosSection(todos: project.todos, members: project.members, onAdd: { showingAddTodo = true }, onUpdate: updateTodos)
                
                // Members Section
                MembersSection(
                    members: project.members,
                    canManageMembers: isOwner,
                    onAddMember: { showingShare = true },
                    onRemoveMember: { userId in
                        memberToRemove = userId
                        showingRemoveMemberConfirmation = true
                    }
                )
                
                // Sub-Projects Section
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Sub-Projects")
                            .font(.headline)
                        if !subProjects.isEmpty {
                            Text("(\(subProjects.count))")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        Button(action: { showingCreateSubProject = true }) {
                            Image(systemName: "plus.circle.fill")
                        }
                    }
                    .padding(.horizontal)
                    
                    if subProjects.isEmpty {
                        Text("No sub-projects yet")
                            .foregroundColor(.gray)
                            .italic()
                            .padding()
                    } else {
                        ForEach(subProjects) { subProject in
                            NavigationLink(destination: ProjectDetailView(project: subProject)) {
                                ProjectRowView(project: subProject)
                            }
                        }
                    }
                }
                
                // Action Buttons
                VStack(spacing: 10) {
                    Button(action: { showingShare = true }) {
                        Label("Share Project", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    
                    if isOwner {
                        Button(action: { showingDeleteConfirmation = true }) {
                            Label("Delete Project", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                    }
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingShare) {
            ShareView(itemType: "project", itemId: project.id ?? "", itemTitle: project.title, workspaceId: project.workspaceId)
        }
        .sheet(isPresented: $showingAddURL) {
            AddURLView { url in
                project.urls.append(url)
                firebase.updateProject(project)
            }
        }
        .sheet(isPresented: $showingAddTodo) {
            AddTodoView(members: project.members) { todo in
                project.todos.append(todo)
                firebase.updateProject(project)
            }
        }
        .sheet(isPresented: $showingCreateSubProject) {
            CreateProjectView(workspaceId: project.workspaceId, parentProjectId: project.id ?? "", onError: { error in
                errorMessage = error
                showingError = true
            })
        }
        .alert("Delete Project?", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                firebase.deleteProject(project) { error in
                    if let error = error {
                        errorMessage = error.localizedDescription
                        showingError = true
                    } else {
                        dismiss()
                    }
                }
            }
        } message: {
            Text("Are you sure you want to delete '\(project.title)' and all its sub-projects? This action cannot be undone.")
        }
        .alert("Remove Member?", isPresented: $showingRemoveMemberConfirmation) {
            Button("Cancel", role: .cancel) {
                memberToRemove = nil
            }
            Button("Remove", role: .destructive) {
                if let userId = memberToRemove {
                    firebase.removeMemberFromProject(project, userId: userId) { error in
                        if let error = error {
                            errorMessage = error.localizedDescription
                            showingError = true
                        }
                        memberToRemove = nil
                    }
                }
            }
        } message: {
            if let userId = memberToRemove,
               let member = project.members.first(where: { $0.userId == userId }) {
                Text("Remove \(member.displayName) from this project and all its sub-projects?")
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .onAppear {
            refreshProject()
            print("ProjectDetailView appeared for: \(project.title)")
            print("Project ID: \(project.id ?? "nil")")
            print("Sub-projects count: \(subProjects.count)")
            for subProject in subProjects {
                print("  - Sub-project: \(subProject.title)")
            }
        }
        .onChange(of: firebase.allProjects) { _ in
            refreshProject()
        }
    }
    
    func refreshProject() {
        if let updated = firebase.allProjects.first(where: { $0.id == project.id }) {
            project = updated
            print("Project refreshed: \(project.title)")
        }
    }
    
    func updateURLs(_ urls: [URLItem]) {
        project.urls = urls
        firebase.updateProject(project)
    }
    
    func updateTodos(_ todos: [TodoItem]) {
        project.todos = todos
        firebase.updateProject(project)
    }
}

struct ProjectRowView: View {
    @EnvironmentObject var firebase: FirebaseManager
    let project: Project
    
    var subProjectCount: Int {
        firebase.getSubProjects(forProject: project.id ?? "").count
    }
    
    var isOwner: Bool {
        firebase.isOwner(of: project)
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(project.title)
                        .font(.headline)
                    
                    if !isOwner {
                        Image(systemName: "person.2.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }
                
                Text(project.description)
                    .font(.caption)
                    .foregroundColor(.gray)
                    .lineLimit(2)
                
                HStack(spacing: 8) {
                    if subProjectCount > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "folder.fill")
                                .font(.caption2)
                            Text("\(subProjectCount) sub-project\(subProjectCount == 1 ? "" : "s")")
                                .font(.caption2)
                        }
                        .foregroundColor(.green)
                    }
                    
                    if !isOwner, let owner = project.members.first(where: { $0.role == .owner }) {
                        HStack(spacing: 4) {
                            Image(systemName: "person.circle")
                                .font(.caption2)
                            Text(owner.displayName)
                                .font(.caption2)
                        }
                        .foregroundColor(.blue)
                    }
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
        .padding(.horizontal)
    }
}

// MARK: - URLs Section
struct URLsSection: View {
    let urls: [URLItem]
    let onAdd: () -> Void
    let onUpdate: ([URLItem]) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("URLs")
                    .font(.headline)
                Spacer()
                Button(action: onAdd) {
                    Image(systemName: "plus.circle.fill")
                }
            }
            .padding(.horizontal)
            
            if urls.isEmpty {
                Text("No URLs added yet")
                    .foregroundColor(.gray)
                    .italic()
                    .padding()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 15) {
                        ForEach(urls) { urlItem in
                            URLCardView(urlItem: urlItem, onDelete: {
                                var newURLs = urls
                                newURLs.removeAll { $0.id == urlItem.id }
                                onUpdate(newURLs)
                            })
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
}

struct URLCardView: View {
    let urlItem: URLItem
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(urlItem.title)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                }
            }
            
            Link(destination: URL(string: urlItem.url) ?? URL(string: "https://google.com")!) {
                Text(urlItem.url)
                    .font(.caption)
                    .foregroundColor(.blue)
                    .lineLimit(2)
            }
            
            Text(urlItem.addedAt, style: .date)
                .font(.caption2)
                .foregroundColor(.gray)
        }
        .padding()
        .frame(width: 200)
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }
}

// MARK: - Todos Section
struct TodosSection: View {
    let todos: [TodoItem]
    let members: [WorkspaceMember]
    let onAdd: () -> Void
    let onUpdate: ([TodoItem]) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("To-Do List")
                    .font(.headline)
                Spacer()
                Button(action: onAdd) {
                    Image(systemName: "plus.circle.fill")
                }
            }
            .padding(.horizontal)
            
            if todos.isEmpty {
                Text("No tasks added yet")
                    .foregroundColor(.gray)
                    .italic()
                    .padding()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 15) {
                        ForEach(todos) { todo in
                            TodoCardView(todo: todo, members: members, onToggle: {
                                var newTodos = todos
                                if let index = newTodos.firstIndex(where: { $0.id == todo.id }) {
                                    newTodos[index].isCompleted.toggle()
                                    onUpdate(newTodos)
                                }
                            }, onDelete: {
                                var newTodos = todos
                                newTodos.removeAll { $0.id == todo.id }
                                onUpdate(newTodos)
                            })
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
}

struct TodoCardView: View {
    let todo: TodoItem
    let members: [WorkspaceMember]
    let onToggle: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(action: onToggle) {
                    Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(todo.isCompleted ? .green : .gray)
                }
                
                Text(todo.title)
                    .font(.headline)
                    .strikethrough(todo.isCompleted)
                    .lineLimit(2)
                
                Spacer()
                
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                }
            }
            
            if let assignedName = todo.assignedToName {
                HStack {
                    Image(systemName: "person.circle")
                        .font(.caption)
                    Text(assignedName)
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            
            if let dueDate = todo.dueDate {
                HStack {
                    Image(systemName: "calendar")
                        .font(.caption)
                    Text(dueDate, style: .date)
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
        }
        .padding()
        .frame(width: 200)
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }
}

// MARK: - Members Section
struct MembersSection: View {
    @EnvironmentObject var firebase: FirebaseManager
    let members: [WorkspaceMember]
    var canManageMembers: Bool = false
    var onAddMember: (() -> Void)? = nil
    var onRemoveMember: ((String) -> Void)? = nil
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Members")
                    .font(.headline)
                Text("(\(members.count))")
                    .font(.caption)
                    .foregroundColor(.gray)
                Spacer()
                if canManageMembers, let onAdd = onAddMember {
                    Button(action: onAdd) {
                        Image(systemName: "person.badge.plus")
                            .foregroundColor(.blue)
                    }
                }
            }
            .padding(.horizontal)
            
            ForEach(members) { member in
                HStack {
                    if let photoURL = member.photoURL, let url = URL(string: photoURL) {
                        AsyncImage(url: url) { image in
                            image
                                .resizable()
                                .scaledToFill()
                        } placeholder: {
                            Image(systemName: "person.circle.fill")
                                .foregroundColor(.blue)
                        }
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                    } else {
                        Image(systemName: "person.circle.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.blue)
                    }
                    
                    VStack(alignment: .leading) {
                        Text(member.displayName)
                            .font(.subheadline)
                        Text(member.email)
                            .font(.caption)
                            .foregroundColor(.gray)
                        Text(member.role.rawValue)
                            .font(.caption2)
                            .foregroundColor(.blue)
                    }
                    
                    Spacer()
                    
                    if canManageMembers, member.role != .owner, let onRemove = onRemoveMember {
                        Button(action: { onRemove(member.userId) }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.red)
                        }
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal)
            }
        }
    }
}

// MARK: - Create Workspace View
struct CreateWorkspaceView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var firebase: FirebaseManager
    @State private var title = ""
    @State private var description = ""
    @State private var isCreating = false
    let onError: (String) -> Void
    
    var body: some View {
        NavigationView {
            Form {
                TextField("Title", text: $title)
                TextField("Description", text: $description)
            }
            .navigationTitle("New Workspace")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        isCreating = true
                        firebase.createWorkspace(title: title, description: description) { error in
                            isCreating = false
                            if let error = error {
                                onError(error.localizedDescription)
                            } else {
                                dismiss()
                            }
                        }
                    }
                    .disabled(title.isEmpty || isCreating)
                }
            }
        }
    }
}

// MARK: - Create Project View
struct CreateProjectView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var firebase: FirebaseManager
    @State private var title = ""
    @State private var description = ""
    @State private var isCreating = false
    let workspaceId: String
    let parentProjectId: String?
    let onError: (String) -> Void
    
    var body: some View {
        NavigationView {
            Form {
                TextField("Title", text: $title)
                TextField("Description", text: $description)
            }
            .navigationTitle(parentProjectId == nil ? "New Project" : "New Sub-Project")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        isCreating = true
                        firebase.createProject(title: title, description: description, workspaceId: workspaceId, parentProjectId: parentProjectId) { error in
                            isCreating = false
                            if let error = error {
                                onError(error.localizedDescription)
                            } else {
                                dismiss()
                            }
                        }
                    }
                    .disabled(title.isEmpty || isCreating)
                }
            }
        }
    }
}

// MARK: - Add URL View
struct AddURLView: View {
    @Environment(\.dismiss) var dismiss
    @State private var url = ""
    @State private var title = ""
    let onAdd: (URLItem) -> Void
    
    var body: some View {
        NavigationView {
            Form {
                TextField("Title", text: $title)
                TextField("URL", text: $url)
                    .autocapitalization(.none)
            }
            .navigationTitle("Add URL")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let urlItem = URLItem(url: url, title: title, addedAt: Date())
                        onAdd(urlItem)
                        dismiss()
                    }
                    .disabled(title.isEmpty || url.isEmpty)
                }
            }
        }
    }
}

// MARK: - Add Todo View
struct AddTodoView: View {
    @Environment(\.dismiss) var dismiss
    @State private var title = ""
    @State private var selectedMember: WorkspaceMember?
    @State private var dueDate = Date()
    @State private var hasDueDate = false
    let members: [WorkspaceMember]
    let onAdd: (TodoItem) -> Void
    
    var body: some View {
        NavigationView {
            Form {
                TextField("Task", text: $title)
                
                Section("Assign To") {
                    Picker("Member", selection: $selectedMember) {
                        Text("Unassigned").tag(nil as WorkspaceMember?)
                        ForEach(members) { member in
                            Text(member.displayName).tag(member as WorkspaceMember?)
                        }
                    }
                }
                
                Section("Due Date") {
                    Toggle("Set Due Date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Due Date", selection: $dueDate, displayedComponents: .date)
                    }
                }
            }
            .navigationTitle("Add Task")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let todo = TodoItem(
                            title: title,
                            isCompleted: false,
                            assignedTo: selectedMember?.userId,
                            assignedToEmail: selectedMember?.email,
                            assignedToName: selectedMember?.displayName,
                            createdAt: Date(),
                            dueDate: hasDueDate ? dueDate : nil
                        )
                        onAdd(todo)
                        dismiss()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }
}

// MARK: - Share View
struct ShareView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var firebase: FirebaseManager
    @State private var email = ""
    @State private var selectedRole: UserRole = .member
    let itemType: String
    let itemId: String
    let itemTitle: String
    let workspaceId: String?
    
    var body: some View {
        NavigationView {
            Form {
                TextField("Email", text: $email)
                    .autocapitalization(.none)
                    .keyboardType(.emailAddress)
                
                Picker("Role", selection: $selectedRole) {
                    ForEach(UserRole.allCases, id: \.self) { role in
                        Text(role.rawValue).tag(role)
                    }
                }
                
                Section {
                    if itemType == "workspace" {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Share entire workspace with all projects")
                                .font(.caption)
                                .foregroundColor(.gray)
                            Text("• User will get access to all current projects")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text("• User will automatically get access to new projects added later")
                                .font(.caption2)
                                .foregroundColor(.gray)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Share this project and all its sub-projects")
                                .font(.caption)
                                .foregroundColor(.gray)
                            Text("• User will get access to all current sub-projects")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text("• User will automatically get access to new sub-projects added later")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text("• Changes to members, URLs, and todos sync automatically")
                                .font(.caption2)
                                .foregroundColor(.gray)
                        }
                    }
                }
                .listRowBackground(Color.blue.opacity(0.05))
            }
            .navigationTitle("Share \(itemType.capitalized)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        firebase.sendShareRequest(itemType: itemType, itemId: itemId, itemTitle: itemTitle, workspaceId: workspaceId, toEmail: email, role: selectedRole)
                        dismiss()
                    }
                    .disabled(email.isEmpty)
                }
            }
        }
    }
}

// MARK: - Share Requests View
struct ShareRequestsView: View {
    @EnvironmentObject var firebase: FirebaseManager
    
    var body: some View {
        NavigationView {
            List {
                if firebase.shareRequests.isEmpty {
                    Text("No pending requests")
                        .foregroundColor(.gray)
                        .italic()
                } else {
                    ForEach(firebase.shareRequests) { request in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(request.fromUserName)
                                    .font(.headline)
                                Spacer()
                                Text(request.itemType.capitalized)
                                    .font(.caption)
                                    .padding(4)
                                    .background(Color.blue.opacity(0.2))
                                    .cornerRadius(4)
                            }
                            
                            Text(request.itemTitle)
                                .font(.subheadline)
                                .foregroundColor(.gray)
                            
                            Text("From: \(request.fromUserEmail)")
                                .font(.caption)
                                .foregroundColor(.gray)
                            
                            Text("Role: \(request.role.rawValue)")
                                .font(.caption)
                                .foregroundColor(.blue)
                            
                            HStack {
                                Button("Accept") {
                                    firebase.acceptShareRequest(request)
                                }
                                .buttonStyle(.borderedProminent)
                                
                                Button("Decline") {
                                    firebase.declineShareRequest(request)
                                }
                                .buttonStyle(.bordered)
                            }
                            .padding(.top, 5)
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
            .navigationTitle("Share Requests")
        }
    }
}

// MARK: - Settings View
struct SettingsView: View {
    @EnvironmentObject var firebase: FirebaseManager
    
    var body: some View {
        NavigationView {
            Form {
                Section("Account") {
                    if let user = firebase.userProfile {
                        HStack {
                            if let photoURL = user.photoURL, let url = URL(string: photoURL) {
                                AsyncImage(url: url) { image in
                                    image
                                        .resizable()
                                        .scaledToFill()
                                } placeholder: {
                                    Image(systemName: "person.circle.fill")
                                        .foregroundColor(.blue)
                                }
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .font(.system(size: 60))
                                    .foregroundColor(.blue)
                            }
                            
                            VStack(alignment: .leading) {
                                Text(user.displayName)
                                    .font(.headline)
                                Text(user.email)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                }
                
                Section("Preferences") {
                    if let settings = firebase.userProfile?.settings {
                        Toggle("Notifications", isOn: .constant(settings.notifications))
                        Text("Theme: \(settings.theme)")
                        Text("Language: \(settings.language)")
                    }
                }
                
                Section {
                    Button("Sign Out") {
                        firebase.signOut()
                    }
                    .foregroundColor(.red)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
