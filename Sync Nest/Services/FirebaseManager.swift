import SwiftUI
import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices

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
