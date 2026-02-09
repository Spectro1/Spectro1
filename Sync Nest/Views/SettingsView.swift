import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import Combine
import GoogleSignIn
import AuthenticationServices





// MARK: - Settings View
struct SettingsView: View {
    @EnvironmentObject var firebase: FirebaseManager
    
    var body: some View {
        NavigationView {
            Form {
                Section("Account") {
                    if let user = firebase.userProfile {
                        HStack {
                            if let photoURL = user.photoURL, let url = URL(string: photoURL) {
                                AsyncImage(url: url) { image in
                                    image
                                        .resizable()
                                        .scaledToFill()
                                } placeholder: {
                                    Image(systemName: "person.circle.fill")
                                        .foregroundColor(.blue)
                                }
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .font(.system(size: 60))
                                    .foregroundColor(.blue)
                            }
                            
                            VStack(alignment: .leading) {
                                Text(user.displayName)
                                    .font(.headline)
                                Text(user.email)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                }
                
                Section("Preferences") {
                    if let settings = firebase.userProfile?.settings {
                        Toggle("Notifications", isOn: .constant(settings.notifications))
                        Text("Theme: \(settings.theme)")
                        Text("Language: \(settings.language)")
                    }
                }
                
                Section {
                    Button("Sign Out") {
                        firebase.signOut()
                    }
                    .foregroundColor(.red)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
