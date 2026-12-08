import Foundation
import Observation

@MainActor
@Observable
final class AccountSession {
    private(set) var user: AccountUser?
    private(set) var isDeviceOnly = false
    private(set) var token: String?

    var canEnterApp: Bool { user != nil || isDeviceOnly }

    private let tokenKey = "cloud.token"
    private let userKey = "cloud.user"
    private let deviceKey = "gymbro.auth.deviceOnly"
    private let google = GoogleSignInCoordinator()

    init() {
        UserDefaults.standard.removeObject(forKey: "gymbro.auth.session.v1")
        restore()
    }

    func continueOnDevice() {
        isDeviceOnly = true
        UserDefaults.standard.set(true, forKey: deviceKey)
        GymBroHaptics.success()
    }

    func signInWithGoogle() async -> String? {
        do {
            let credential = try await google.signIn()
            saveCloud(token: credential.token, user: credential.user)
            GymBroHaptics.success()
            return nil
        } catch CloudAPIError.cancelled {
            return nil
        } catch {
            GymBroHaptics.warning()
            return error.localizedDescription
        }
    }

    func refreshSession() async {
        guard let token else { return }
        do {
            let session = try await CloudAPI.shared.session(token: token)
            if session.authenticated, let user = session.user {
                self.user = user
                persist(user)
            } else {
                signOut()
            }
        } catch CloudAPIError.unauthorized {
            signOut()
        } catch {
            // Keep the cached profile when the network is down or the server is not configured yet.
        }
    }

    func setTrainer(_ isTrainer: Bool) async -> String? {
        guard let token, var current = user else { return L10n.text("Sign in with Google first.") }
        let previous = current.isTrainer
        current.isTrainer = isTrainer
        applyProfile(current)
        do {
            let updated = try await CloudAPI.shared.updateProfile(token: token, isTrainer: isTrainer)
            applyProfile(updated)
            GymBroHaptics.success()
            return nil
        } catch CloudAPIError.unauthorized {
            signOut()
            return nil
        } catch {
            current.isTrainer = previous
            applyProfile(current)
            GymBroHaptics.warning()
            return error.localizedDescription
        }
    }

    func deleteAccount() async -> String? {
        guard let token else { return L10n.text("Sign in with Google first.") }
        do {
            try await CloudAPI.shared.deleteAccount(token: token)
            signOut()
            return nil
        } catch CloudAPIError.unauthorized {
            signOut()
            return nil
        } catch {
            GymBroHaptics.warning()
            return error.localizedDescription
        }
    }

    func applyProfile(_ user: AccountUser) {
        guard self.user?.id == user.id else { return }
        self.user = user
        persist(user)
    }

    func signOut() {
        token = nil
        user = nil
        isDeviceOnly = false
        UserDefaults.standard.set(false, forKey: deviceKey)
        KeychainStore.delete(tokenKey)
        KeychainStore.delete(userKey)
        GymBroHaptics.selection()
    }

    private func restore() {
        if let token = KeychainStore.get(tokenKey),
           let raw = KeychainStore.get(userKey),
           let data = raw.data(using: .utf8),
           let user = try? JSONDecoder().decode(AccountUser.self, from: data) {
            self.token = token
            self.user = user
            isDeviceOnly = false
            return
        }
        isDeviceOnly = UserDefaults.standard.bool(forKey: deviceKey)
    }

    private func saveCloud(token: String, user: AccountUser) {
        self.token = token
        self.user = user
        isDeviceOnly = false
        UserDefaults.standard.set(false, forKey: deviceKey)
        KeychainStore.set(token, for: tokenKey)
        persist(user)
    }

    private func persist(_ user: AccountUser) {
        guard let data = try? JSONEncoder().encode(user),
              let text = String(data: data, encoding: .utf8) else { return }
        KeychainStore.set(text, for: userKey)
    }
}
