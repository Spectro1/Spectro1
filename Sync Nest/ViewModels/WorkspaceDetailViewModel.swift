import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices

//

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
