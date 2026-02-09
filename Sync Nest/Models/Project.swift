import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices

// MARK: - Models
struct User: Identifiable, Codable {
    @DocumentID var id: String?
    var email: String
    var displayName: String
    var photoURL: String?
    var createdAt: Date
    var settings: UserSettings
    
    init(id: String? = nil, email: String, displayName: String, photoURL: String? = nil, settings: UserSettings = UserSettings()) {
        self.id = id
        self.email = email
        self.displayName = displayName
        self.photoURL = photoURL
        self.createdAt = Date()
        self.settings = settings
    }
}

struct UserSettings: Codable {
    var notifications: Bool = true
    var theme: String = "light"
    var language: String = "en"
}

enum UserRole: String, Codable, CaseIterable, Hashable {
    case owner = "Owner"
    case admin = "Admin"
    case member = "Member"
    case viewer = "Viewer"
}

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

struct Project: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var title: String
    var description: String
    var createdAt: Date
    var createdBy: String
    var workspaceId: String
    var parentProjectId: String?
    var members: [WorkspaceMember]
    var urls: [URLItem]
    var todos: [TodoItem]
}

struct URLItem: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var url: String
    var title: String
    var addedAt: Date
}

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

struct ShareRequest: Identifiable, Codable {
    @DocumentID var id: String?
    var fromUserId: String
    var fromUserEmail: String
    var fromUserName: String
    var toUserEmail: String
    var itemType: String // "workspace" or "project"
    var itemId: String
    var itemTitle: String
    var workspaceId: String? // For projects, store the workspace they belong to
    var role: UserRole
    var createdAt: Date
    var status: String // "pending", "accepted", "declined"
}
