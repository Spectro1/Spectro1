import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices
//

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
