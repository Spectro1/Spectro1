//import Foundation
//import FirebaseAuth
//import FirebaseFirestore
//
//@MainActor
//final class WorkspaceDetailViewModel: ObservableObject {
//    @Published var workspace: Workspace
//    @Published var projects: [Project] = []
//    @Published var todos: [TodoItem] = []
//    @Published var errorMessage: String?
//
//    private let db = FirebaseManager.shared.db
//    private var workspaceListener: ListenerRegistration?
//    private var projectListener: ListenerRegistration?
//    private var todoListener: ListenerRegistration?
//
//    init(workspace: Workspace) {
//        self.workspace = workspace
//    }
//
//    func startListening() {
//        guard let workspaceId = workspace.id else { return }
//        workspaceListener?.remove()
//        workspaceListener = db.collection("workspaces").document(workspaceId)
//            .addSnapshotListener { [weak self] snapshot, error in
//                if let error { self?.errorMessage = error.localizedDescription; return }
//                if let workspace = try? snapshot?.data(as: Workspace.self) {
//                    self?.workspace = workspace
//                }
//            }
//        projectListener?.remove()
//        projectListener = db.collection("projects")
//            .whereField("workspaceId", isEqualTo: workspaceId)
//            .order(by: "createdAt", descending: true)
//            .addSnapshotListener { [weak self] snapshot, error in
//                if let error { self?.errorMessage = error.localizedDescription; return }
//                let all = snapshot?.documents.compactMap { try? $0.data(as: Project.self) } ?? []
//                self?.projects = all.filter { $0.parentProjectId == nil }
//            }
//
//        todoListener?.remove()
//        todoListener = db.collection("todos")
//            .whereField("workspaceId", isEqualTo: workspaceId)
//            .order(by: "createdAt", descending: true)
//            .addSnapshotListener { [weak self] snapshot, error in
//                if let error { self?.errorMessage = error.localizedDescription; return }
//                let all = snapshot?.documents.compactMap { try? $0.data(as: TodoItem.self) } ?? []
//                self?.todos = all.filter { $0.projectId == nil }
//            }
//    }
//
//    func stopListening() {
//        workspaceListener?.remove()
//        projectListener?.remove()
//        todoListener?.remove()
//    }
//
//    func addURL(_ url: String) async {
//        guard let workspaceId = workspace.id else { return }
//        do {
//            try await db.collection("workspaces").document(workspaceId)
//                .updateData(["urlList": FieldValue.arrayUnion([url])])
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    func removeURL(_ url: String) async {
//        guard let workspaceId = workspace.id else { return }
//        do {
//            try await db.collection("workspaces").document(workspaceId)
//                .updateData(["urlList": FieldValue.arrayRemove([url])])
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    func addMemberByEmail(_ email: String) async {
//        guard let workspaceId = workspace.id else { return }
//        do {
//            let snapshot = try await db.collection("users").whereField("email", isEqualTo: email).getDocuments()
//            guard let userDoc = snapshot.documents.first else {
//                errorMessage = "No user with that email."
//                return
//            }
//            let uid = userDoc.documentID
//            try await db.collection("workspaces").document(workspaceId)
//                .updateData(["memberIds": FieldValue.arrayUnion([uid])])
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    func createProject(name: String) async {
//        guard let workspaceId = workspace.id else { return }
//        let project = Project(
//            id: nil,
//            workspaceId: workspaceId,
//            parentProjectId: nil,
//            name: name,
//            memberIds: workspace.memberIds,
//            createdAt: Date()
//        )
//        do {
//            _ = try db.collection("projects").addDocument(from: project)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    func createTodo(title: String, dueDate: Date?, assignedToUserId: String?) async {
//        guard let workspaceId = workspace.id else { return }
//        let todo = TodoItem(
//            id: nil,
//            workspaceId: workspaceId,
//            projectId: nil,
//            title: title,
//            dueDate: dueDate,
//            assignedToUserId: assignedToUserId,
//            isDone: false,
//            createdAt: Date()
//        )
//        do {
//            _ = try db.collection("todos").addDocument(from: todo)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//}
