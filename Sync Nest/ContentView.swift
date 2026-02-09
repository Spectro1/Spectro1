import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices
//
// MARK: - Main Content View
struct ContentView: View {
    @StateObject private var firebase = FirebaseManager.shared
    
    var body: some View {
        Group {
            if firebase.currentUser != nil {
                MainView()
            } else {
                AuthView()
            }
        }
        .environmentObject(firebase)
    }
}
