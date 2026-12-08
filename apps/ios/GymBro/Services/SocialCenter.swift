import Foundation
import Observation

struct SocialPerson: Codable, Equatable, Hashable, Sendable, Identifiable {
    let linkId: UUID
    let id: UUID
    let displayName: String
    let avatarURL: String?
    let isTrainer: Bool
}

struct TrainerInvite: Codable, Equatable, Hashable, Sendable {
    let code: String
    let expiresAt: Date
}

struct SocialOverview: Codable, Equatable, Sendable {
    let user: AccountUser
    let trainers: [SocialPerson]
    let clients: [SocialPerson]
    let invite: TrainerInvite?
    let activities: [SharedActivity]?
    let conversations: [ConversationSummary]?
}

struct SharedActivity: Codable, Equatable, Hashable, Sendable, Identifiable {
    let id: UUID
    let ownerId: UUID
    let ownerName: String
    let recipientId: UUID
    let recipientName: String
    let kind: String
    let title: String
    let summary: String
    let performedAt: Date
}

struct ConversationUser: Codable, Equatable, Hashable, Sendable, Identifiable {
    let id: UUID
    let displayName: String
    let avatarURL: String?
    let isTrainer: Bool
}

struct ChatPreview: Codable, Equatable, Hashable, Sendable {
    let body: String
    let createdAt: Date
    let senderId: UUID
}

struct ConversationSummary: Codable, Equatable, Hashable, Sendable, Identifiable {
    let id: UUID
    let otherUser: ConversationUser
    let lastMessage: ChatPreview?
}

struct ChatMessage: Codable, Equatable, Hashable, Sendable, Identifiable {
    let id: UUID
    let senderId: UUID
    let body: String
    let createdAt: Date
}

struct ShareActivityBody: Encodable, Sendable {
    let recipientId: UUID
    let localActivityId: String
    let kind: String
    let title: String
    let summary: String
    let performedAt: Date
}

@MainActor
@Observable
final class SocialCenter {
    private(set) var overview: SocialOverview?
    private(set) var activities: [SharedActivity] = []
    private(set) var conversations: [ConversationSummary] = []
    private(set) var isLoading = false
    private(set) var unavailableReason: String?

    func refresh(account: AccountSession) async {
        guard let token = account.token, account.user != nil else {
            overview = nil
            activities = []
            conversations = []
            unavailableReason = nil
            isLoading = false
            return
        }
        if overview == nil { isLoading = true }
        defer { isLoading = false }
        do {
            let nextOverview = try await CloudAPI.shared.overview(token: token)
            overview = nextOverview
            if let bundledActivities = nextOverview.activities, let bundledConversations = nextOverview.conversations {
                activities = bundledActivities
                conversations = bundledConversations
            } else {
                async let activitiesTask = CloudAPI.shared.activities(token: token)
                async let conversationsTask = CloudAPI.shared.conversations(token: token)
                activities = try await activitiesTask
                conversations = try await conversationsTask
            }
            unavailableReason = nil
            account.applyProfile(nextOverview.user)
        } catch CloudAPIError.unauthorized {
            account.signOut()
        } catch {
            unavailableReason = error.localizedDescription
        }
    }

    func createInvite(account: AccountSession) async -> String? {
        await mutate(account: account) { token in
            _ = try await CloudAPI.shared.createInvite(token: token)
        }
    }

    func redeem(code: String, account: AccountSession) async -> String? {
        await mutate(account: account) { token in
            _ = try await CloudAPI.shared.redeem(token: token, code: code)
        }
    }

    func removeLink(_ id: UUID, account: AccountSession) async -> String? {
        await mutate(account: account) { token in
            try await CloudAPI.shared.removeLink(token: token, id: id)
        }
    }

    func share(_ session: WorkoutSession, with person: SocialPerson, account: AccountSession) async -> String? {
        guard let performedAt = session.endedAt else {
            return L10n.text("Finish the workout before sharing it.")
        }
        return await shareSummary(
            with: person,
            localActivityId: session.id.uuidString.lowercased(),
            kind: session.activityKind.rawValue,
            title: String(session.name.prefix(120)),
            summary: WorkoutFormatting.shareSummary(for: session),
            performedAt: performedAt,
            account: account
        )
    }

    func shareSummary(
        with person: SocialPerson,
        localActivityId: String,
        kind: String,
        title: String,
        summary: String,
        performedAt: Date,
        account: AccountSession
    ) async -> String? {
        await mutate(account: account) { token in
            _ = try await CloudAPI.shared.share(
                token: token,
                body: ShareActivityBody(
                    recipientId: person.id,
                    localActivityId: localActivityId,
                    kind: kind,
                    title: String(title.prefix(120)),
                    summary: String(summary.prefix(2000)),
                    performedAt: performedAt
                )
            )
        }
    }

    func openChat(with person: SocialPerson, account: AccountSession) async -> Result<ConversationSummary, CloudAPIError> {
        guard let token = account.token else {
            return .failure(.transport(L10n.text("Sign in with Google first.")))
        }
        do {
            let conversation = try await CloudAPI.shared.openConversation(token: token, userID: person.id)
            if let index = conversations.firstIndex(where: { $0.id == conversation.id }) {
                conversations[index] = conversation
            } else {
                conversations.insert(conversation, at: 0)
            }
            return .success(conversation)
        } catch let error as CloudAPIError {
            if case .unauthorized = error { account.signOut() }
            return .failure(error)
        } catch {
            return .failure(.transport(error.localizedDescription))
        }
    }

    func messages(conversationID: UUID, account: AccountSession) async throws -> [ChatMessage] {
        guard let token = account.token else {
            throw CloudAPIError.transport(L10n.text("Sign in with Google first."))
        }
        return try await CloudAPI.shared.messages(token: token, conversationID: conversationID)
    }

    func send(_ text: String, conversationID: UUID, account: AccountSession) async throws -> ChatMessage {
        guard let token = account.token else {
            throw CloudAPIError.transport(L10n.text("Sign in with Google first."))
        }
        return try await CloudAPI.shared.sendMessage(token: token, conversationID: conversationID, body: text)
    }

    private func mutate(account: AccountSession, _ work: (String) async throws -> Void) async -> String? {
        guard let token = account.token else { return L10n.text("Sign in with Google first.") }
        do {
            try await work(token)
            await refresh(account: account)
            GymBroHaptics.success()
            return nil
        } catch CloudAPIError.unauthorized {
            account.signOut()
            return nil
        } catch {
            GymBroHaptics.warning()
            return error.localizedDescription
        }
    }
}
