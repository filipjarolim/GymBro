import SwiftUI

struct LoginView: View {
    @Environment(AccountSession.self) private var account

    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var googleAvailable = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text(GymBroManifest.productName)
                        .font(.largeTitle.bold())
                    Text(
                        googleAvailable
                            ? L10n.text("Sign in with Google to train with a coach, share workouts, and chat. Workouts still stay on this iPhone until you share them.")
                            : L10n.text("Continue on this device to log workouts, food, and Bro tips. Google sign-in appears when the account server is ready.")
                    )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 40)
                .gymBroAppearAnimation(index: 0)

                VStack(spacing: 14) {
                    if let errorMessage {
                        GymBroErrorBanner(message: errorMessage)
                    }

                    if googleAvailable {
                    Button {
                        Task { await signIn() }
                    } label: {
                        Group {
                            if isWorking {
                                ProgressView()
                            } else {
                                    Text(L10n.text("Continue with Google"))
                                }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.gymBroGlass)
                    .disabled(isWorking)
                    }

                    Button(L10n.text("Continue on this device")) {
                        account.continueOnDevice()
                    }
                    .buttonStyle(.gymBro)
                    .disabled(isWorking)
                }
                .padding(.horizontal, 24)
                .gymBroAppearAnimation(index: 1)

                Spacer()
            }
            .padding(.bottom, 32)
            .background(Color(.systemGroupedBackground))
            .sensoryFeedback(.success, trigger: account.canEnterApp)
            .task {
                await AppConfigurationService.shared.refreshIfNeeded()
                googleAvailable = AppConfigurationService.shared.isGoogleSignInAvailable
            }
            .overlay(alignment: .topTrailing) {
                LanguageMenu()
                    .padding(.top, 8)
                    .padding(.trailing, 16)
            }
        }
    }

    private func signIn() async {
        isWorking = true
        errorMessage = nil
        errorMessage = await account.signInWithGoogle()
        isWorking = false
    }
}
