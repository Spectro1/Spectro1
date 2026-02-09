//import Foundation
//import Combine
//import FirebaseAuth
//import FirebaseFirestore
//import FirebaseFirestoreSwift
//
//
//
//
//@MainActor
//final class AuthViewModel: ObservableObject {
//    @Published var user: UserProfile?
//    @Published var isLoading = false
//    @Published var errorMessage: String?
//
//    private var authHandle: AuthStateDidChangeListenerHandle?
//    private let db = FirebaseManager.shared.db
//
//    init() {
//        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, firebaseUser in
//            guard let self else { return }
//            Task { await self.loadUserProfile(firebaseUser: firebaseUser) }
//        }
//    }
//
//    deinit {
//        if let handle = authHandle {
//            Auth.auth().removeStateDidChangeListener(handle)
//        }
//    }
//
//    func signUp(email: String, password: String, displayName: String) async {
//        isLoading = true
//        errorMessage = nil
//        do {
//            let result = try await Auth.auth().createUser(withEmail: email, password: password)
//            try await updateProfile(uid: result.user.uid, email: email, displayName: displayName, photoURL: nil)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//        isLoading = false
//    }
//
//    func signIn(email: String, password: String) async {
//        isLoading = true
//        errorMessage = nil
//        do {
//            _ = try await Auth.auth().signIn(withEmail: email, password: password)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//        isLoading = false
//    }
//
//    func signInWithGoogle() async {
//        isLoading = true
//        errorMessage = nil
//        do {
//            let result = try await GoogleSignInHandler.shared.signIn()
//            let firebaseUser = result.user
//            try await updateProfile(
//                uid: firebaseUser.uid,
//                email: firebaseUser.email ?? "",
//                displayName: firebaseUser.displayName ?? "",
//                photoURL: firebaseUser.photoURL?.absoluteString
//            )
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//        isLoading = false
//    }
//
//    func signOut() {
//        try? Auth.auth().signOut()
//        user = nil
//    }
//
//    func updateDisplayName(_ name: String) async {
//        guard let uid = Auth.auth().currentUser?.uid, let email = user?.email else { return }
//        do {
//            try await updateProfile(uid: uid, email: email, displayName: name, photoURL: user?.photoURL)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    func updatePhotoURL(_ url: String?) async {
//        guard let uid = Auth.auth().currentUser?.uid, let email = user?.email else { return }
//        do {
//            try await updateProfile(uid: uid, email: email, displayName: user?.displayName ?? "", photoURL: url)
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//
//    private func updateProfile(uid: String, email: String, displayName: String, photoURL: String?) async throws {
//        let profile = UserProfile(id: uid, email: email, displayName: displayName, photoURL: photoURL)
//        try db.collection("users").document(uid).setData(from: profile, merge: true)
//    }
//
//    private func loadUserProfile(firebaseUser: User?) async {
//        guard let firebaseUser else {
//            user = nil
//            return
//        }
//        do {
//            let doc = try await db.collection("users").document(firebaseUser.uid).getDocument()
//            if let profile = try doc.data(as: UserProfile.self) {
//                user = profile
//            } else {
//                let fallback = UserProfile(
//                    id: firebaseUser.uid,
//                    email: firebaseUser.email ?? "",
//                    displayName: firebaseUser.displayName ?? "",
//                    photoURL: firebaseUser.photoURL?.absoluteString
//                )
//                user = fallback
//                try await db.collection("users").document(firebaseUser.uid).setData(from: fallback, merge: true)
//            }
//        } catch {
//            errorMessage = error.localizedDescription
//        }
//    }
//}
