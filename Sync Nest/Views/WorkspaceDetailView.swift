//import SwiftUI
//
//struct WorkspaceDetailView: View {
//    @StateObject private var vm: WorkspaceDetailViewModel
//    @StateObject private var usersVM = UsersViewModel()
//    @State private var newURL = ""
//    @State private var newProjectName = ""
//    @State private var newTodoTitle = ""
//    @State private var newTodoDueDate = Date()
//    @State private var hasDueDate = false
//    @State private var selectedAssigneeId: String?
//    @State private var inviteEmail = ""
//
//    init(workspace: Workspace) {
//        _vm = StateObject(wrappedValue: WorkspaceDetailViewModel(workspace: workspace))
//    }
//
//    var body: some View {
//        ScrollView {
//            VStack(alignment: .leading, spacing: 16) {
//                urlSection
//                memberSection
//                projectSection
//                todoSection
//            }
//            .padding()
//        }
//        .navigationTitle(vm.workspace.name)
//        .onAppear {
//            vm.startListening()
//            Task { await usersVM.loadUsers(ids: vm.workspace.memberIds) }
//        }
//        .onChange(of: vm.workspace.memberIds) { _, newValue in
//            Task { await usersVM.loadUsers(ids: newValue) }
//        }
//        .onDisappear { vm.stopListening() }
//    }
//
//    private var urlSection: some View {
//        VStack(alignment: .leading, spacing: 8) {
//            Text("Links").font(.headline)
//            ScrollView(.horizontal, showsIndicators: false) {
//                HStack {
//                    ForEach(vm.workspace.urlList, id: \.self) { url in
//                        HStack(spacing: 6) {
//                            Image(systemName: "link")
//                            Text(url)
//                                .lineLimit(1)
//                        }
//                        .padding(.vertical, 6)
//                        .padding(.horizontal, 10)
//                        .background(.thinMaterial)
//                        .clipShape(Capsule())
//                        .contextMenu {
//                            Button("Remove") {
//                                Task { await vm.removeURL(url) }
//                            }
//                        }
//                    }
//                }
//            }
//            HStack {
//                TextField("Add URL", text: $newURL)
//                    .textInputAutocapitalization(.never)
//                    .textFieldStyle(.roundedBorder)
//                Button("Add") {
//                    Task {
//                        await vm.addURL(newURL)
//                        newURL = ""
//                    }
//                }
//                .disabled(newURL.isEmpty)
//            }
//        }
//    }
//
//    private var memberSection: some View {
//        VStack(alignment: .leading, spacing: 8) {
//            Text("Members").font(.headline)
//            ScrollView(.horizontal, showsIndicators: false) {
//                HStack {
//                    ForEach(usersVM.users) { user in
//                        VStack {
//                            if let url = URL(string: user.photoURL ?? "") {
//                                AsyncImage(url: url) { image in
//                                    image.resizable().scaledToFill()
//                                } placeholder: {
//                                    Color.gray.opacity(0.2)
//                                }
//                                .frame(width: 36, height: 36)
//                                .clipShape(Circle())
//                            } else {
//                                Circle().fill(Color.gray.opacity(0.3))
//                                    .frame(width: 36, height: 36)
//                            }
//                            Text(user.displayName.isEmpty ? user.email : user.displayName)
//                                .font(.caption2)
//                                .lineLimit(1)
//                        }
//                    }
//                }
//            }
//            HStack {
//                TextField("Invite by email", text: $inviteEmail)
//                    .textInputAutocapitalization(.never)
//                    .textFieldStyle(.roundedBorder)
//                Button("Add") {
//                    Task {
//                        await vm.addMemberByEmail(inviteEmail)
//                        inviteEmail = ""
//                        await usersVM.loadUsers(ids: vm.workspace.memberIds)
//                    }
//                }
//                .disabled(inviteEmail.isEmpty)
//            }
//        }
//    }
//
//    private var projectSection: some View {
//        VStack(alignment: .leading, spacing: 8) {
//            Text("Projects").font(.headline)
//            ForEach(vm.projects) { project in
//                NavigationLink(value: project) {
//                    Text(project.name)
//                }
//            }
//            HStack {
//                TextField("New project", text: $newProjectName)
//                    .textFieldStyle(.roundedBorder)
//                Button("Create") {
//                    Task {
//                        await vm.createProject(name: newProjectName)
//                        newProjectName = ""
//                    }
//                }
//                .disabled(newProjectName.isEmpty)
//            }
//        }
//        .navigationDestination(for: Project.self) { project in
//            ProjectDetailView(project: project)
//        }
//    }
//
//    private var todoSection: some View {
//        VStack(alignment: .leading, spacing: 8) {
//            Text("Workspace Todos").font(.headline)
//            ForEach(vm.todos) { todo in
//                TodoRow(todo: todo, users: usersVM.users)
//            }
//            VStack(alignment: .leading, spacing: 8) {
//                TextField("New todo", text: $newTodoTitle)
//                    .textFieldStyle(.roundedBorder)
//                Toggle("Add due date", isOn: $hasDueDate)
//                if hasDueDate {
//                    DatePicker("Due", selection: $newTodoDueDate, displayedComponents: [.date])
//                }
//                Picker("Assign to", selection: $selectedAssigneeId) {
//                    Text("Unassigned").tag(String?.none)
//                    ForEach(usersVM.users) { user in
//                        Text(user.displayName.isEmpty ? user.email : user.displayName)
//                            .tag(String?(user.id))
//                    }
//                }
//                Button("Add Todo") {
//                    Task {
//                        await vm.createTodo(
//                            title: newTodoTitle,
//                            dueDate: hasDueDate ? newTodoDueDate : nil,
//                            assignedToUserId: selectedAssigneeId
//                        )
//                        newTodoTitle = ""
//                        hasDueDate = false
//                        selectedAssigneeId = nil
//                    }
//                }
//                .disabled(newTodoTitle.isEmpty)
//            }
//        }
//    }
//}
//
//struct TodoRow: View {
//    let todo: TodoItem
//    let users: [UserProfile]
//
//    var body: some View {
//        HStack {
//            VStack(alignment: .leading) {
//                Text(todo.title)
//                if let due = todo.dueDate {
//                    Text("Due \(due.formatted(date: .abbreviated, time: .omitted))")
//                        .font(.caption)
//                        .foregroundColor(.secondary)
//                }
//            }
//            Spacer()
//            if let assignedId = todo.assignedToUserId,
//               let user = users.first(where: { $0.id == assignedId }) {
//                Text(user.displayName.isEmpty ? user.email : user.displayName)
//                    .font(.caption)
//                    .padding(6)
//                    .background(.thinMaterial)
//                    .clipShape(Capsule())
//            }
//        }
//        .padding(.vertical, 4)
//    }
//}
