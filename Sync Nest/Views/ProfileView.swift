import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices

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
