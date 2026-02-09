//import SwiftUI
//
//struct ProfileView: View {
//    @EnvironmentObject private var authVM: AuthViewModel
//    @State private var displayName = ""
//    @State private var photoURL = ""
//
//    var body: some View {
//        NavigationStack {
//            Form {
//                if let url = URL(string: photoURL), !photoURL.isEmpty {
//                    AsyncImage(url: url) { image in
//                        image.resizable().scaledToFill()
//                    } placeholder: {
//                        Color.gray.opacity(0.2)
//                    }
//                    .frame(width: 72, height: 72)
//                    .clipShape(Circle())
//                }
//
//                TextField("Display name", text: $displayName)
//                TextField("Photo URL", text: $photoURL)
//                    .textInputAutocapitalization(.never)
//            }
//            .navigationTitle("Profile")
//            .toolbar {
//                ToolbarItem(placement: .confirmationAction) {
//                    Button("Save") {
//                        Task {
//                            await authVM.updateDisplayName(displayName)
//                            await authVM.updatePhotoURL(photoURL.isEmpty ? nil : photoURL)
//                        }
//                    }
//                }
//            }
//        }
//        .onAppear {
//            displayName = authVM.user?.displayName ?? ""
//            photoURL = authVM.user?.photoURL ?? ""
//        }
//    }
//}
