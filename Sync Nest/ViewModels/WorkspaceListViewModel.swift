//import Foundation
//import FirebaseAuth
//import FirebaseFirestore
//import SwiftUI
//
//@MainActor
//final class WorkspaceListViewModel: ObservableObject {
//    @Published var workspaces: [Workspace] = []
//    @Published var errorMessage: String?
//
//    private let db = FirebaseManager.shared.db
//    private var listener: ListenerRegistration?
//
//    func startListening() {
//        guard let uid = Auth.auth().currentUser?.uid else { return }
//        listener?.remove()
//        listener = db.collection("workspaces")
//            .whereField("memberIds", arrayContains: uid)
//            .order(by: "createdAt", descending: true)
//            .addSnapshotListener { [weak self] snapshot, error in
//                if let error { self?.errorMessage = error.localizedDescription; return }
//                self?.workspaces = snapshot?.documents.compactMap { try? $0.data(as: Workspace.self) } ?? []
//            }
//    }
//
//    func stopListening() {
//        listener?.remove()
//        listener = nil
//    }
//
//    func createWorkspace(name: String) async {
//        guard let uid = Auth.auth().currentUser?.uid else { return }
//        let workspace = Workspace(
//            id: nil,
//            name: name,
//            ownerId: uid,
//            memberIds: [uid],
//            urlList: [],
//            createdAt: Date()
//        )
//        do {
//            _ = try db.collection("workspaces").addDocument(from: workspace)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//}
