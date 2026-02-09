//import Foundation
//import FirebaseFirestore
//
//
//@MainActor
//final class ProjectDetailViewModel: ObservableObject {
//    @Published var project: Project
//    @Published var subprojects: [Project] = []
//    @Published var todos: [TodoItem] = []
//    @Published var errorMessage: String?
//
//    private let db = FirebaseManager.shared.db
//    private var projectListener: ListenerRegistration?
//    private var todoListener: ListenerRegistration?
//
//    init(project: Project) {
//        self.project = project
//    }
//
//    func startListening() {
//        guard let projectId = project.id else { return }
//        projectListener?.remove()
//        projectListener = db.collection("projects")
//            .whereField("parentProjectId", isEqualTo: projectId)
//            .order(by: "createdAt", descending: true)
//            .addSnapshotListener { [weak self] snapshot, error in
//                if let error { self?.errorMessage = error.localizedDescription; return }
//                self?.subprojects = snapshot?.documents.compactMap { try? $0.data(as: Project.self) } ?? []
//            }
//
//        todoListener?.remove()
//        todoListener = db.collection("todos")
//            .whereField("projectId", isEqualTo: projectId)
//            .order(by: "createdAt", descending: true)
//            .addSnapshotListener { [weak self] snapshot, error in
//                if let error { self?.errorMessage = error.localizedDescription; return }
//                self?.todos = snapshot?.documents.compactMap { try? $0.data(as: TodoItem.self) } ?? []
//            }
//    }
//
//    func stopListening() {
//        projectListener?.remove()
//        todoListener?.remove()
//    }
//
//    func createSubproject(name: String) async {
//        guard let projectId = project.id else { return }
//        let sub = Project(
//            id: nil,
//            workspaceId: project.workspaceId,
//            parentProjectId: projectId,
//            name: name,
//            memberIds: project.memberIds,
//            createdAt: Date()
//        )
//        do {
//            _ = try db.collection("projects").addDocument(from: sub)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    func createTodo(title: String, dueDate: Date?, assignedToUserId: String?) async {
//        let todo = TodoItem(
//            id: nil,
//            workspaceId: project.workspaceId,
//            projectId: project.id,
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
