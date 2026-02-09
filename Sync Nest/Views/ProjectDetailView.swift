//import SwiftUI
//
//struct ProjectDetailView: View {
//    @StateObject private var vm: ProjectDetailViewModel
//    @StateObject private var usersVM = UsersViewModel()
//    @State private var newSubprojectName = ""
//    @State private var newTodoTitle = ""
//    @State private var newTodoDueDate = Date()
//    @State private var hasDueDate = false
//    @State private var selectedAssigneeId: String?
//
//    init(project: Project) {
//        _vm = StateObject(wrappedValue: ProjectDetailViewModel(project: project))
//    }
//
//    var body: some View {
//        ScrollView {
//            VStack(alignment: .leading, spacing: 16) {
//                subprojectSection
//                todoSection
//            }
//            .padding()
//        }
//        .navigationTitle(vm.project.name)
//        .onAppear {
//            vm.startListening()
//            Task { await usersVM.loadUsers(ids: vm.project.memberIds) }
//        }
//        .onDisappear { vm.stopListening() }
//    }
//
//    private var subprojectSection: some View {
//        VStack(alignment: .leading, spacing: 8) {
//            Text("Subprojects").font(.headline)
//            ForEach(vm.subprojects) { project in
//                NavigationLink(value: project) {
//                    Text(project.name)
//                }
//            }
//            HStack {
//                TextField("New subproject", text: $newSubprojectName)
//                    .textFieldStyle(.roundedBorder)
//                Button("Create") {
//                    Task {
//                        await vm.createSubproject(name: newSubprojectName)
//                        newSubprojectName = ""
//                    }
//                }
//                .disabled(newSubprojectName.isEmpty)
//            }
//        }
//        .navigationDestination(for: Project.self) { project in
//            ProjectDetailView(project: project)
//        }
//    }
//
//    private var todoSection: some View {
//        VStack(alignment: .leading, spacing: 8) {
//            Text("Project Todos").font(.headline)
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
