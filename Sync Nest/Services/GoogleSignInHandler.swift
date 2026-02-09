//import Foundation
//import UIKit
//import FirebaseCore
//import FirebaseAuth
//
//import GoogleSignInSwift
//
//final class GoogleSignInHandler {
//    static let shared = GoogleSignInHandler()
//
//    func handle(url: URL) -> Bool {
//        return GIDSignIn.sharedInstance.handle(url)
//    }
//
//    func signIn() async throws -> AuthDataResult {
//        guard let clientID = FirebaseApp.app()?.options.clientID else {
//            throw AuthError.missingClientID
//        }
//
//        let config = GIDConfiguration(clientID: clientID)
//        GIDSignIn.sharedInstance.configuration = config
//
//        guard let rootVC = await Self.rootViewController() else {
//            throw AuthError.missingRootViewController
//        }
//
//        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootVC)
//        let user = result.user
//        guard let idToken = user.idToken?.tokenString else {
//            throw AuthError.missingIDToken
//        }
//
//        let accessToken = user.accessToken.tokenString
//        let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: accessToken)
//        return try await Auth.auth().signIn(with: credential)
//    }
//
//    private static func rootViewController() async -> UIViewController? {
//        await MainActor.run {
//            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
//                return nil
//            }
//            return scene.windows.first { $0.isKeyWindow }?.rootViewController
//        }
//    }
//}
//
//enum AuthError: Error {
//    case missingClientID
//    case missingRootViewController
//    case missingIDToken
//}
