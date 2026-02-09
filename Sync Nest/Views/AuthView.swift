//import SwiftUI
////import GoogleSignInSwift
//import GoogleSignIn
//
//struct AuthView: View {
//    @EnvironmentObject private var authVM: AuthViewModel
//    @State private var email = ""
//    @State private var password = ""
//    @State private var displayName = ""
//    @State private var isSignUp = false
// 
//    var body: some View {
//        VStack(spacing: 16) {
//            Text("Workspace")
//                .font(.largeTitle.bold())
//
//            if isSignUp {
//                TextField("Display name", text: $displayName)
//                    .textInputAutocapitalization(.words)
//                    .textFieldStyle(.roundedBorder)
//            }
//
//            TextField("Email", text: $email)
//                .textInputAutocapitalization(.never)
//                .keyboardType(.emailAddress)
//                .textFieldStyle(.roundedBorder)
//
//            SecureField("Password", text: $password)
//                .textFieldStyle(.roundedBorder)
//
//            Button(isSignUp ? "Create Account" : "Sign In") {
//                Task {
//                    if isSignUp {
//                        await authVM.signUp(email: email, password: password, displayName: displayName)
//                    } else {
//                        await authVM.signIn(email: email, password: password)
//                    }
//                }
//            }
//            .buttonStyle(.borderedProminent)
//
//            GoogleSignInButton {
//                Task { await authVM.signInWithGoogle() }
//            }
//            .frame(height: 44)
//
//            Button(isSignUp ? "Have an account? Sign In" : "New here? Create account") {
//                isSignUp.toggle()
//            }
//            .font(.footnote)
//
//            if let error = authVM.errorMessage {
//                Text(error)
//                    .foregroundColor(.red)
//                    .font(.footnote)
//            }
//        }
//        .padding()
//    }
//}
