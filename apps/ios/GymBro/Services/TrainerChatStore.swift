import Foundation
import Observation

@MainActor
@Observable
final class TrainerChatStore {
    private(set) var messages: [TrainerChatMessage] = []
    private(set) var isCoachTyping = false
    private var isGenerating = false

    private let storageKey = "gymbro.trainer.chat.v1"
    private let libraryKey = "gymbro.trainer.chats.v2"
    private let maxStoredMessages = 120
    private let maxChats = 40
    private var persistTask: Task<Void, Never>?
    private var replyTask: Task<Bool, Never>?
    private var titleTask: Task<Void, Never>?
    private var generationID = UUID()
    private var records: [BroChatRecord] = []

    private(set) var chats: [BroChatSummary] = []
    private(set) var activeChatID = UUID()
    private(set) var chatTitle = ""
    private var titleIsGenerated = false

    var isBusy: Bool { isGenerating }

    var canClear: Bool {
        messages.count > 1 || isGenerating
    }

    /// Last thing the athlete asked — for “Ask again” / reuse chips.
    var lastUserPrompt: String? {
        messages.last(where: { $0.role == .user })?.body
    }

    /// Coach replies in the thread (excludes welcome-only noise for badges).
    var coachReplyCount: Int {
        max(0, messages.filter { $0.role == .coach }.count - 1)
    }

    init() {
        load()
        if records.isEmpty {
            let thread = welcomeThread()
            records = [thread]
            show(thread, persist: true)
        }
        publishChats()
        scheduleTitleIfNeeded()
    }

    func startNewChat() {
        let hasUser = messages.contains { $0.role == .user }
        guard hasUser else {
            GymBroHaptics.selection()
            return
        }
        generationID = UUID()
        replyTask?.cancel()
        titleTask?.cancel()
        finishGenerating()
        rememberActive()
        let thread = welcomeThread()
        records.insert(thread, at: 0)
        if records.count > maxChats {
            records = Array(records.prefix(maxChats))
        }
        show(thread, persist: true)
        GymBroHaptics.selection()
    }

    func openChat(_ id: UUID) {
        guard id != activeChatID, let thread = records.first(where: { $0.id == id }) else { return }
        generationID = UUID()
        replyTask?.cancel()
        titleTask?.cancel()
        finishGenerating()
        rememberActive()
        show(thread, persist: true)
        GymBroHaptics.selection()
        scheduleTitleIfNeeded()
    }

    /// Stops the in-flight reply and keeps whatever Bro already wrote.
    func stop() {
        generationID = UUID()
        replyTask?.cancel()
    }

    /// Returns `true` when a coach reply was appended (so callers can count quota).
    @discardableResult
    func send(_ raw: String, workoutCount: Int, streakDays: Int, recentLifts: [String] = []) async -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isGenerating else { return false }

        messages.append(TrainerChatMessage(role: .user, body: text))
        trimIfNeeded()
        schedulePersist()
        GymBroHaptics.chatSend()

        let token = UUID()
        generationID = token
        isGenerating = true
        isCoachTyping = true
        GymBroHaptics.chatTyping()
        let transcript = messages.dropLast().suffix(8).map { message in
            let who = message.role == .user ? "Athlete" : "Bro"
            return "\(who): \(message.plainText)"
        }.joined(separator: "\n")
        let brief = GymBroIntelligence.athleteBrief(
            streakDays: streakDays,
            workoutCount: workoutCount,
            bodyMassKg: HealthKitService.shared.snapshot.bodyMassKg
        )
        BroAgentInbox.begin(userText: text)

        let task = Task { @MainActor in
            var coachID: UUID?
            var produced = false
            let stream = GymBroIntelligence.coachAnswerStream(user: text, brief: brief, transcript: transcript)
            for await answer in stream {
                if Task.isCancelled || generationID != token { break }
                isCoachTyping = false
                coachID = apply(answer, to: coachID)
                produced = coachID != nil
            }
            guard !Task.isCancelled, generationID == token else {
                finishGenerating()
                schedulePersist()
                return produced
            }
            if !produced {
                let local = TrainerCoachAgent.localAnswer(
                    to: text,
                    workoutCount: workoutCount,
                    streakDays: streakDays,
                    recentLifts: recentLifts
                )
                coachID = apply(local, to: nil)
                produced = coachID != nil
            }
            if let coachID {
                attachAgentCards(to: coachID)
            }
            finishGenerating()
            schedulePersist()
            if produced {
                GymBroHaptics.chatReply()
                scheduleTitleIfNeeded()
            }
            return produced
        }
        replyTask = task
        return await task.value
    }

    private func apply(_ answer: BroCoachAnswer, to existing: UUID?) -> UUID? {
        let lead = answer.lead.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lead.isEmpty || !answer.blocks.isEmpty else { return existing }
        if let existing, let index = messages.lastIndex(where: { $0.id == existing }) {
            messages[index].body = lead
            messages[index].blocks = stableBlocks(answer.blocks, previous: messages[index].blocks)
            return existing
        }
        let message = TrainerChatMessage(role: .coach, body: lead, blocks: answer.blocks)
        messages.append(message)
        trimIfNeeded()
        return message.id
    }

    /// Keep row identity while a streamed reply fills in, so cards don't remount every token.
    private func stableBlocks(_ blocks: [TrainerChatBlock], previous: [TrainerChatBlock]) -> [TrainerChatBlock] {
        blocks.enumerated().map { index, block in
            guard previous.indices.contains(index) else { return block }
            var copy = block
            copy.id = previous[index].id
            copy.rows = block.rows.enumerated().map { rowIndex, row in
                guard previous[index].rows.indices.contains(rowIndex) else { return row }
                var copy = row
                copy.id = previous[index].rows[rowIndex].id
                return copy
            }
            return copy
        }
    }

    private func attachAgentCards(to id: UUID) {
        guard let index = messages.lastIndex(where: { $0.id == id }) else { return }
        let queued = BroAgentInbox.peek()
        if let preset = queued.workout, !messages[index].blocks.contains(where: { $0.kind == "workout" }) {
            let rows = preset.exercises.map { exercise in
                TrainerChatFact(
                    label: exercise.name,
                    value: exercise.targetReps.map { "\($0) reps" } ?? "",
                    note: exercise.note ?? ""
                )
            }
            messages[index].blocks.append(
                TrainerChatBlock(kind: "workout", title: preset.name, rows: rows)
            )
        }
        if !queued.foods.isEmpty, !messages[index].blocks.contains(where: { $0.kind == "food" }) {
            let rows = queued.foods.map { entry in
                TrainerChatFact(label: entry.name, value: "\(Int(entry.grams.rounded())) g")
            }
            messages[index].blocks.append(
                TrainerChatBlock(kind: "food", title: L10n.text("Log"), rows: rows)
            )
        }
    }

    private func finishGenerating() {
        isGenerating = false
        isCoachTyping = false
    }

    /// Re-ask Bro using the last user message (handy when the reply missed).
    @discardableResult
    func askAgain(workoutCount: Int, streakDays: Int, recentLifts: [String] = []) async -> Bool {
        guard let lastUser = messages.last(where: { $0.role == .user })?.body else { return false }
        guard !isGenerating else { return false }
        if messages.last?.role == .coach {
            messages.removeLast()
        }
        if messages.last?.role == .user, messages.last?.body == lastUser {
            messages.removeLast()
        }
        return await send(lastUser, workoutCount: workoutCount, streakDays: streakDays, recentLifts: recentLifts)
    }

    func clearConversation() {
        generationID = UUID()
        replyTask?.cancel()
        titleTask?.cancel()
        finishGenerating()
        chatTitle = ""
        titleIsGenerated = false
        seedWelcome()
        GymBroHaptics.warning()
    }

    /// Plain-text transcript for copy / share.
    func transcript() -> String {
        messages.map { message in
            let who = message.role == .user ? L10n.text("You") : L10n.text("Bro")
            return "\(who): \(message.plainText)"
        }
        .joined(separator: "\n\n")
    }

    /// Contextual starter prompts — shown when the thread is still short.
    func suggestedPrompts(workoutCount: Int, streakDays: Int) -> [String] {
        var prompts: [String] = [
            L10n.text("Plan today’s workout"),
            L10n.text("How do I bench press?"),
            L10n.text("What should I eat after training?"),
        ]
        if streakDays > 0 {
            prompts.insert(L10n.text("How do I keep my streak?"), at: 1)
        } else if workoutCount == 0 {
            prompts.insert(L10n.text("How do I start lifting?"), at: 0)
        } else {
            prompts.insert(L10n.text("How should I progress next?"), at: 1)
        }
        return Array(prompts.prefix(4))
    }

    /// Follow-ups after Bro has already answered, based on the last card.
    func followUpPrompts() -> [String] {
        switch messages.last?.blocks.first?.kind {
        case "workout":
            return [
                L10n.text("Make it shorter"),
                L10n.text("Swap an exercise"),
                L10n.text("What should I eat after?"),
            ]
        case "food":
            return [
                L10n.text("Higher protein"),
                L10n.text("Fewer calories"),
                L10n.text("What should I train with that?"),
            ]
        case "exercise":
            return [
                L10n.text("Common mistakes"),
                L10n.text("What weight should I start with?"),
                L10n.text("Put it in a workout"),
            ]
        case "stats":
            return [
                L10n.text("What should I train next?"),
                L10n.text("What should I eat today?"),
                L10n.text("Shorter"),
            ]
        default:
            return [
                L10n.text("Turn that into a workout"),
                L10n.text("Show it as a table"),
                L10n.text("What should I eat with that?"),
                L10n.text("Shorter"),
            ]
        }
    }

    var showsSuggestions: Bool {
        !isBusy && messages.count <= 2
    }

    var showsFollowUps: Bool {
        !isBusy && messages.count > 2 && messages.last?.role == .coach
    }

    private func seedWelcome() {
        messages = [
            TrainerChatMessage(
                role: .coach,
                body: L10n.text("Ask for a workout, how to do a lift, or what to eat. I’ll answer with a plan you can actually use.")
            ),
        ]
        schedulePersist()
    }

    private func welcomeThread() -> BroChatRecord {
        BroChatRecord(
            id: UUID(),
            title: "",
            titleIsGenerated: false,
            updatedAt: .now,
            messages: [
                TrainerChatMessage(
                    role: .coach,
                    body: L10n.text("Ask for a workout, how to do a lift, or what to eat. I’ll answer with a plan you can actually use.")
                ),
            ]
        )
    }

    private func show(_ thread: BroChatRecord, persist: Bool) {
        activeChatID = thread.id
        chatTitle = thread.title
        titleIsGenerated = thread.titleIsGenerated
        messages = thread.messages
        publishChats()
        if persist { schedulePersist() }
    }

    private func rememberActive() {
        guard let index = records.firstIndex(where: { $0.id == activeChatID }) else { return }
        records[index].messages = messages
        records[index].title = chatTitle
        records[index].titleIsGenerated = titleIsGenerated
        records[index].updatedAt = messages.last?.createdAt ?? .now
    }

    private func publishChats() {
        chats = records
            .sorted { $0.updatedAt > $1.updatedAt }
            .map { BroChatSummary(id: $0.id, title: $0.title, updatedAt: $0.updatedAt) }
    }

    /// Names the chat once Bro has a real question to go on. One shot per thread.
    private func scheduleTitleIfNeeded() {
        guard !titleIsGenerated else { return }
        guard let user = messages.first(where: { $0.role == .user })?.body else { return }
        let welcomeID = messages.first?.id
        let coach = messages.last(where: { $0.role == .coach && $0.id != welcomeID })?.body ?? ""
        let chatID = activeChatID
        titleTask?.cancel()
        titleTask = Task { @MainActor in
            let name = await Self.generatedTitle(user: user, coach: coach)
            guard !Task.isCancelled, activeChatID == chatID else { return }
            chatTitle = name
            titleIsGenerated = true
            rememberActive()
            schedulePersist()
        }
    }

    private static func generatedTitle(user: String, coach: String) async -> String {
        let prompt = GymBroPrompt(
            instructions: "Name this coaching chat in 2 to 4 words. No quotes. No punctuation. Use the athlete's language.",
            prompt: "Athlete: \(user.prefix(280))\nBro: \(coach.prefix(280))"
        )
        if let raw = await GymBroModels.active.text(prompt) {
            let line = raw.split(whereSeparator: \.isNewline).first.map(String.init) ?? raw
            let cleaned = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”.").union(.whitespacesAndNewlines))
            if (2...36).contains(cleaned.count) { return cleaned }
        }
        let words = user.split(whereSeparator: \.isWhitespace).prefix(4).joined(separator: " ")
        return String(words.prefix(36))
    }

    private func trimIfNeeded() {
        guard messages.count > maxStoredMessages else { return }
        messages = Array(messages.suffix(maxStoredMessages))
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: libraryKey),
           let library = try? JSONDecoder().decode(BroChatLibrary.self, from: data),
           !library.threads.isEmpty {
            records = library.threads
            let active = records.first { $0.id == library.activeID } ?? records[0]
            show(active, persist: false)
            return
        }
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([TrainerChatMessage].self, from: data),
              !decoded.isEmpty
        else { return }
        var thread = welcomeThread()
        thread.messages = Array(decoded.suffix(maxStoredMessages))
        thread.updatedAt = decoded.last?.createdAt ?? .now
        records = [thread]
        show(thread, persist: false)
    }

    /// Coalesce disk writes so rapid send/typing doesn’t hitch the main thread.
    private func schedulePersist() {
        rememberActive()
        publishChats()
        persistTask?.cancel()
        let snapshot = BroChatLibrary(activeID: activeChatID, threads: records)
        persistTask = Task { [libraryKey] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            UserDefaults.standard.set(data, forKey: libraryKey)
        }
    }
}

struct BroChatSummary: Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var updatedAt: Date
}

private struct BroChatRecord: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    var titleIsGenerated: Bool
    var updatedAt: Date
    var messages: [TrainerChatMessage]
}

private struct BroChatLibrary: Codable {
    var activeID: UUID
    var threads: [BroChatRecord]
}
