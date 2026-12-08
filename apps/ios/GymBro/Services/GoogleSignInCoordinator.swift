import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

final class GoogleSignInCoordinator: NSObject, ASWebAuthenticationPresentationContextProviding, @unchecked Sendable {
    private var session: ASWebAuthenticationSession?
    private let lock = NSLock()

    @MainActor
    func signIn() async throws -> CloudAPI.Credential {
        let verifier = Self.randomVerifier()
        let challenge = Self.challenge(for: verifier)
        let url = try await CloudAPI.shared.googleStart(codeChallenge: challenge)
        let callback = try await authenticate(url: url)
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if let error = items.first(where: { $0.name == "error" })?.value {
            throw CloudAPIError.server(code: error)
        }
        guard
            let code = items.first(where: { $0.name == "code" })?.value,
            let state = items.first(where: { $0.name == "state" })?.value
        else {
            throw CloudAPIError.transport(L10n.text("Google did not return a sign-in result."))
        }
        return try await CloudAPI.shared.googleFinish(code: code, codeVerifier: verifier, state: state)
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        if Thread.isMainThread {
            return MainActor.assumeIsolated { Self.anchor() }
        }
        return DispatchQueue.main.sync {
            MainActor.assumeIsolated { Self.anchor() }
        }
    }

    @MainActor
    private func authenticate(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let gate = ResumeGate()
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "gymbro") { [weak self] callback, error in
                self?.clearSession()
                gate.finish {
                    if let error {
                        let nsError = error as NSError
                        if nsError.domain == ASWebAuthenticationSessionError.errorDomain,
                           nsError.code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                            continuation.resume(throwing: CloudAPIError.cancelled)
                        } else {
                            continuation.resume(throwing: CloudAPIError.transport(error.localizedDescription))
                        }
                        return
                    }
                    guard let callback else {
                        continuation.resume(throwing: CloudAPIError.transport(L10n.text("Google did not return to GymBro.")))
                        return
                    }
                    continuation.resume(returning: callback)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            lock.lock()
            self.session = session
            lock.unlock()
            if !session.start() {
                clearSession()
                gate.finish {
                    continuation.resume(throwing: CloudAPIError.transport(L10n.text("Couldn’t open Google sign-in.")))
                }
            }
        }
    }

    private func clearSession() {
        lock.lock()
        session = nil
        lock.unlock()
    }

    @MainActor
    private static func anchor() -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let window = scenes.compactMap(\.keyWindow).first {
            return window
        }
        if let scene = scenes.first {
            return ASPresentationAnchor(windowScene: scene)
        }
        return ASPresentationAnchor()
    }

    private static func randomVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            bytes = (0 ..< 32).map { _ in UInt8.random(in: 0 ... 255) }
        }
        return Data(bytes).base64URLEncodedString()
    }

    private static func challenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64URLEncodedString()
    }
}

private final class ResumeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var resumed = false

    func finish(_ body: () -> Void) {
        lock.lock()
        let shouldResume = !resumed
        resumed = true
        lock.unlock()
        if shouldResume { body() }
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
