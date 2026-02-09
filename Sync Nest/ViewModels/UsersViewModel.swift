//import Foundation
//import FirebaseFirestore
//
//@MainActor
//final class UsersViewModel: ObservableObject {
//    @Published var users: [UserProfile] = []
//    @Published var errorMessage: String?
//
//    private let db = FirebaseManager.shared.db
//
//    func loadUsers(ids: [String]) async {
//        guard !ids.isEmpty else { users = []; return }
//        do {
//            let chunks = ids.chunked(into: 10)
//            var results: [UserProfile] = []
//            for chunk in chunks {
//                let snapshot = try await db.collection("users").whereField(FieldPath.documentID(), in: chunk).getDocuments()
//                results.append(contentsOf: snapshot.documents.compactMap { try? $0.data(as: UserProfile.self) })
//            }
//            users = results
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//}
//
//private extension Array {
//    func chunked(into size: Int) -> [[Element]] {
//        var result: [[Element]] = []
//        var index = 0
//        while index < count {
//            let end = Swift.min(index + size, count)
//            result.append(Array(self[index..<end]))
//            index += size
//        }
//        return result
//    }
//}
