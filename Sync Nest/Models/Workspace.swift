import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices
//
struct WorkspaceMember: Codable, Identifiable, Hashable {
    var id: String { userId }
    var userId: String
    var email: String
    var displayName: String
    var photoURL: String?
    var role: UserRole
    var addedAt: Date
    
    static func == (lhs: WorkspaceMember, rhs: WorkspaceMember) -> Bool {
        lhs.userId == rhs.userId
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(userId)
    }
}

struct Workspace: Identifiable, Codable {
    @DocumentID var id: String?
    var title: String
    var description: String
    var createdAt: Date
    var createdBy: String
    var members: [WorkspaceMember]
    var urls: [URLItem]
    var todos: [TodoItem]
}
