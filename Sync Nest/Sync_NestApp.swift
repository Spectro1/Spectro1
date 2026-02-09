import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices

// MARK: - App Entry Point
@main
struct WorkspaceApp: App {
    init() {
        FirebaseApp.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}



// MARK: - Main View
struct MainView: View {
    @EnvironmentObject var firebase: FirebaseManager
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            WorkspacesListView()
                .tabItem {
                    Label("Workspaces", systemImage: "folder.fill")
                }
                .tag(0)
            
            AllProjectsView()
                .tabItem {
                    Label("Projects", systemImage: "doc.fill")
                }
                .tag(1)
            
            ShareRequestsView()
                .tabItem {
                    Label("Requests", systemImage: "envelope.fill")
                }
                .badge(firebase.shareRequests.count)
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
        }
    }
}
