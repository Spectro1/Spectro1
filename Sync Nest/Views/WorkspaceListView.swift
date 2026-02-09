import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices
//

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
