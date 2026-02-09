//import SwiftUI
//
//struct WorkspaceListView: View {
//    @EnvironmentObject private var authVM: AuthViewModel
//    @StateObject private var vm = WorkspaceListViewModel()
//    @State private var showCreate = false
//    @State private var newName = ""
//    @State private var showProfile = false
//
//    var body: some View {
//        NavigationStack {
//            List {
//                ForEach(vm.workspaces) { workspace in
//                    NavigationLink(value: workspace) {
//                        VStack(alignment: .leading, spacing: 4) {
//                            Text(workspace.name).font(.headline)
//                            Text("Members: \(workspace.memberIds.count)")
//                                .font(.caption)
//                                .foregroundColor(.secondary)
//                        }
//                    }
//                }
//            }
//            .navigationTitle("Workspaces")
//            .toolbar {
//                ToolbarItem(placement: .navigationBarLeading) {
//                    Button("Profile") { showProfile = true }
//                }
//                ToolbarItem(placement: .navigationBarTrailing) {
//                    Button("Add") { showCreate = true }
//                }
//                ToolbarItem(placement: .bottomBar) {
//                    Button("Sign Out") { authVM.signOut() }
//                }
//            }
//            .navigationDestination(for: Workspace.self) { workspace in
//                WorkspaceDetailView(workspace: workspace)
//            }
//            .sheet(isPresented: $showCreate) {
//                NavigationStack {
//                    Form {
//                        TextField("Workspace name", text: $newName)
//                    }
//                    .navigationTitle("New Workspace")
//                    .toolbar {
//                        ToolbarItem(placement: .cancellationAction) {
//                            Button("Cancel") { showCreate = false }
//                        }
//                        ToolbarItem(placement: .confirmationAction) {
//                            Button("Create") {
//                                Task {
//                                    await vm.createWorkspace(name: newName)
//                                    newName = ""
//                                    showCreate = false
//                                }
//                            }
//                            .disabled(newName.isEmpty)
//                        }
//                    }
//                }
//            }
//            .sheet(isPresented: $showProfile) {
//                ProfileView()
//                    .environmentObject(authVM)
//            }
//        }
//        .onAppear { vm.startListening() }
//        .onDisappear { vm.stopListening() }
//    }
//}
