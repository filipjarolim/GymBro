import SwiftUI

struct AccountManagementView: View {
    @Environment(AccountSession.self) private var account
    @Environment(SocialCenter.self) private var social

    @State private var errorMessage: String?
    @State private var confirmDelete = false
    @State private var isWorking = false

    var body: some View {
        List {
            if let user = account.user {
                Section("Signed in") {
                    LabeledContent("Name", value: user.displayName)
                    if let email = user.email {
                        LabeledContent("Email", value: email)
                    }
                    LabeledContent("Signed in with", value: "Google")
                    if user.isTrainer {
                        Label("Trainer", systemImage: "person.2.fill")
                            .foregroundStyle(.gymBroAccent)
                    }
                }

                Section("Role") {
                    Toggle("Trainer", isOn: trainerBinding)
                        .disabled(isWorking)
                    Text("Trainers can invite athletes, see workouts those athletes share, and chat with them.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section("Account") {
                    Text("You’re using GymBro on this device only.")
                        .foregroundStyle(.secondary)
                    Button("Continue with Google") {
                        Task { await signIn() }
                    }
                    .disabled(isWorking)
                }
            }

            if let errorMessage {
                Section {
                    GymBroErrorBanner(message: errorMessage)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Button("Sign out", role: .destructive) {
                    account.signOut()
                }
                .gymBroDestructive()
                .disabled(account.user == nil && !account.isDeviceOnly)
                if account.user != nil {
                    Button("Delete account", role: .destructive) {
                        confirmDelete = true
                    }
                    .gymBroDestructive()
                    .disabled(isWorking)
                }
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .confirmationDialog(
            "Delete your GymBro account?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete account", role: .destructive) {
                Task { await deleteAccount() }
            }
            .gymBroDestructive()
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes your profile, trainer links, shared workouts, and chats from the server. Workouts on this iPhone stay here.")
        }
    }

    private var trainerBinding: Binding<Bool> {
        Binding(
            get: { account.user?.isTrainer ?? false },
            set: { enabled in
                Task {
                    isWorking = true
                    errorMessage = await account.setTrainer(enabled)
                    if errorMessage == nil {
                        await social.refresh(account: account)
                    }
                    isWorking = false
                }
            }
        )
    }

    private func signIn() async {
        isWorking = true
        errorMessage = await account.signInWithGoogle()
        isWorking = false
    }

    private func deleteAccount() async {
        isWorking = true
        errorMessage = await account.deleteAccount()
        isWorking = false
    }
}
