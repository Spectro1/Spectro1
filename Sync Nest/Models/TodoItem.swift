import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices
//
struct TodoItem: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var title: String
    var isCompleted: Bool
    var assignedTo: String?
    var assignedToEmail: String?
    var assignedToName: String?
    var createdAt: Date
    var dueDate: Date?
}
