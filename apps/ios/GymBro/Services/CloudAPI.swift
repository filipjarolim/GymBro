import Foundation

struct AccountUser: Codable, Equatable, Sendable, Identifiable {
    let id: UUID
    var email: String?
    var displayName: String
    var avatarURL: String?
    var isTrainer: Bool
}

enum CloudAPIError: LocalizedError, Sendable {
    case cancelled
    case notConfigured
    case unauthorized
    case server(code: String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return nil
        case .notConfigured:
            return L10n.text("Google sign-in isn’t available right now. You can continue on this device.")
        case .unauthorized:
            return L10n.text("Your session expired. Sign in again.")
        case .server(let code):
            return Self.sentence(for: code)
        case .transport(let message):
            return message
        }
    }

    private static func sentence(for code: String) -> String {
        switch code {
        case "not_trainer":
            L10n.text("Turn on the trainer role before creating an invite.")
        case "invalid_code":
            L10n.text("That invite code is invalid or expired.")
        case "own_code":
            L10n.text("You can’t join with your own invite code.")
        case "not_linked":
            L10n.text("You can only share and chat with your trainer or clients.")
        case "not_found":
            L10n.text("That conversation or link is no longer available.")
        case "invalid_body":
            L10n.text("Check the text and try again.")
        case "invalid_state":
            L10n.text("That sign-in attempt expired. Try again.")
        case "access_denied":
            L10n.text("Google sign-in was canceled.")
        case "google_error", "google_exchange_failed":
            L10n.text("Google didn’t accept the sign-in. Try again.")
        case "database_unavailable":
            L10n.text("The account server is unreachable.")
        default:
            L10n.text("Something went wrong (\(code)).")
        }
    }
}

enum CloudJSON {
    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = fractional.date(from: value) ?? plain.date(from: value) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date")
        }
        return try decoder.decode(T.self, from: data)
    }

    static func encode(_ value: some Encodable) throws -> Data {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }
        return try encoder.encode(value)
    }
}

actor CloudAPI {
    static let shared = CloudAPI()

    private let session: URLSession
    private struct ErrorBody: Decodable {
        let error: String?
    }
    private struct OKResponse: Decodable { let ok: Bool }
    private struct UserResponse: Decodable { let user: AccountUser }
    private struct StartResponse: Decodable { let authorizationURL: String }
    struct Credential: Decodable, Sendable {
        let token: String
        let user: AccountUser
    }
    struct SessionResponse: Decodable, Sendable {
        let authenticated: Bool
        let user: AccountUser?
    }

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.waitsForConnectivity = false
        session = URLSession(configuration: config)
    }

    func googleStart(codeChallenge: String) async throws -> URL {
        struct Body: Encodable { let codeChallenge: String }
        let start: StartResponse = try await send(
            path: GymBroManifest.APIRoute.googleStart,
            method: "POST",
            body: try CloudJSON.encode(Body(codeChallenge: codeChallenge))
        )
        guard let url = URL(string: start.authorizationURL) else {
            throw CloudAPIError.transport(L10n.text("Google sign-in URL was invalid."))
        }
        return url
    }

    func googleFinish(code: String, codeVerifier: String, state: String) async throws -> Credential {
        struct Body: Encodable {
            let code: String
            let codeVerifier: String
            let state: String
        }
        return try await send(
            path: GymBroManifest.APIRoute.googleFinish,
            method: "POST",
            body: try CloudJSON.encode(Body(code: code, codeVerifier: codeVerifier, state: state))
        )
    }

    func session(token: String) async throws -> SessionResponse {
        try await send(path: GymBroManifest.APIRoute.authSession, token: token)
    }

    func updateProfile(token: String, isTrainer: Bool) async throws -> AccountUser {
        struct Body: Encodable { let isTrainer: Bool }
        let response: UserResponse = try await send(
            path: GymBroManifest.APIRoute.me,
            method: "PATCH",
            token: token,
            body: try CloudJSON.encode(Body(isTrainer: isTrainer))
        )
        return response.user
    }

    func deleteAccount(token: String) async throws {
        let _: OKResponse = try await send(path: GymBroManifest.APIRoute.me, method: "DELETE", token: token)
    }

    func overview(token: String) async throws -> SocialOverview {
        try await send(path: GymBroManifest.APIRoute.socialOverview, token: token)
    }

    func createInvite(token: String) async throws -> TrainerInvite {
        struct Response: Decodable { let invite: TrainerInvite }
        let response: Response = try await send(
            path: GymBroManifest.APIRoute.socialInvites,
            method: "POST",
            token: token,
            body: Data("{}".utf8)
        )
        return response.invite
    }

    func redeem(token: String, code: String) async throws -> SocialPerson {
        struct Body: Encodable { let code: String }
        struct Response: Decodable { let trainer: SocialPerson }
        let response: Response = try await send(
            path: GymBroManifest.APIRoute.socialInviteRedeem,
            method: "POST",
            token: token,
            body: try CloudJSON.encode(Body(code: code))
        )
        return response.trainer
    }

    func removeLink(token: String, id: UUID) async throws {
        let _: OKResponse = try await send(
            path: GymBroManifest.APIRoute.socialLink(id),
            method: "DELETE",
            token: token
        )
    }

    func activities(token: String) async throws -> [SharedActivity] {
        struct Response: Decodable { let activities: [SharedActivity] }
        let response: Response = try await send(path: GymBroManifest.APIRoute.socialActivities, token: token)
        return response.activities
    }

    func share(token: String, body: ShareActivityBody) async throws -> SharedActivity {
        struct Response: Decodable { let activity: SharedActivity }
        let response: Response = try await send(
            path: GymBroManifest.APIRoute.socialActivities,
            method: "POST",
            token: token,
            body: try CloudJSON.encode(body)
        )
        return response.activity
    }

    func conversations(token: String) async throws -> [ConversationSummary] {
        struct Response: Decodable { let conversations: [ConversationSummary] }
        let response: Response = try await send(path: GymBroManifest.APIRoute.socialConversations, token: token)
        return response.conversations
    }

    func openConversation(token: String, userID: UUID) async throws -> ConversationSummary {
        struct Body: Encodable { let userId: UUID }
        struct Response: Decodable { let conversation: ConversationSummary }
        let response: Response = try await send(
            path: GymBroManifest.APIRoute.socialConversations,
            method: "POST",
            token: token,
            body: try CloudJSON.encode(Body(userId: userID))
        )
        return response.conversation
    }

    func messages(token: String, conversationID: UUID) async throws -> [ChatMessage] {
        struct Response: Decodable { let messages: [ChatMessage] }
        let response: Response = try await send(
            path: GymBroManifest.APIRoute.socialMessages(conversationID),
            token: token
        )
        return response.messages
    }

    func sendMessage(token: String, conversationID: UUID, body: String) async throws -> ChatMessage {
        struct Body: Encodable { let body: String }
        struct Response: Decodable { let message: ChatMessage }
        let response: Response = try await send(
            path: GymBroManifest.APIRoute.socialMessages(conversationID),
            method: "POST",
            token: token,
            body: try CloudJSON.encode(Body(body: body))
        )
        return response.message
    }

    private func send<T: Decodable>(
        path: String,
        method: String = "GET",
        token: String? = nil,
        body: Data? = nil
    ) async throws -> T {
        let base = await GymBroAPIClient.shared.baseURL()
        guard let url = URL(string: path, relativeTo: base)?.absoluteURL else {
            throw CloudAPIError.transport(L10n.text("Invalid server URL."))
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("\(GymBroManifest.productName)/1.0", forHTTPHeaderField: "User-Agent")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw CloudAPIError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw CloudAPIError.transport(L10n.text("The server did not answer."))
        }
        guard (200 ... 299).contains(http.statusCode) else {
            let errorBody = try? CloudJSON.decode(ErrorBody.self, from: data)
            if http.statusCode == 501 {
                throw CloudAPIError.notConfigured
            }
            if http.statusCode == 401 {
                throw CloudAPIError.unauthorized
            }
            throw CloudAPIError.server(code: errorBody?.error ?? "http_\(http.statusCode)")
        }
        do {
            return try CloudJSON.decode(T.self, from: data)
        } catch {
            throw CloudAPIError.transport(L10n.text("The server response could not be read."))
        }
    }
}
