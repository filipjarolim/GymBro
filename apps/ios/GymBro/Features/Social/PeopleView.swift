import SwiftUI

struct PeopleView: View {
    @Environment(AccountSession.self) private var account
    @Environment(SocialCenter.self) private var social

    @State private var inviteCode = ""
    @State private var errorMessage: String?
    @State private var isWorking = false
    @State private var chat: ConversationSummary?

    var body: some View {
        Group {
            if account.user == nil {
                signedOut
            } else {
                directory
            }
        }
        .background(Color.clear)
        .navigationDestination(item: $chat) { conversation in
            ChatThreadView(conversation: conversation)
        }
        .task(id: account.user?.id) {
            await social.refresh(account: account)
        }
    }

    private var signedOut: some View {
        ContentUnavailableView {
            Label("Sign in to train together", systemImage: "person.2")
        } description: {
            Text("Google sign-in lets you be a trainer, join a trainer, share workouts, and chat.")
        } actions: {
            Button("Continue with Google") {
                Task {
                    isWorking = true
                    errorMessage = await account.signInWithGoogle()
                    isWorking = false
                }
            }
            .buttonStyle(.gymBroGlass)
            .disabled(isWorking)
            if let errorMessage {
                GymBroErrorBanner(message: errorMessage)
            }
        }
    }

    private var directory: some View {
        List {
            if social.isLoading && social.overview == nil {
                GymBroLoadingRow()
            }
            if let unavailableReason = social.unavailableReason {
                GymBroErrorBanner(message: unavailableReason)
                    .listRowBackground(Color.clear)
            }
            if let errorMessage {
                GymBroErrorBanner(message: errorMessage)
                    .listRowBackground(Color.clear)
            }

            Section("Role") {
                Toggle("Trainer", isOn: trainerBinding)
                    .disabled(isWorking)
                Text("A trainer invites athletes and can receive their shared workouts.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if account.user?.isTrainer == true {
                Section("Invite an athlete") {
                    if let invite = social.overview?.invite {
                        Text(invite.code)
                            .font(.title2.monospaced().weight(.bold))
                        Text(L10n.text("Works once, until \(invite.expiresAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLanguageController.resolvedLocale))). A new code replaces this one."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        ShareLink(item: L10n.text("Join me as a client on GymBro. Invite code: \(invite.code)")) {
                            Label("Send code", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button(social.overview?.invite == nil ? "Create invite code" : "New invite code") {
                        Task { await run { await social.createInvite(account: account) } }
                    }
                    .disabled(isWorking)
                }
            }

            Section("Join a trainer") {
                TextField("Invite code", text: $inviteCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Button("Join") {
                    let code = inviteCode
                    Task {
                        await run {
                            let message = await social.redeem(code: code, account: account)
                            if message == nil { inviteCode = "" }
                            return message
                        }
                    }
                }
                .disabled(isWorking || inviteCode.trimmingCharacters(in: .whitespaces).count < 8)
            }

            if let trainers = social.overview?.trainers, !trainers.isEmpty {
                Section("Your trainers") {
                    ForEach(trainers) { person in
                        personRow(person, role: "Trainer")
                    }
                }
            }

            if let clients = social.overview?.clients, !clients.isEmpty {
                Section("Your athletes") {
                    ForEach(clients) { person in
                        personRow(person, role: "Athlete")
                    }
                }
            }

            Section("Chats") {
                if social.conversations.isEmpty {
                    Text("Chats appear after you connect with a trainer or athlete.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(social.conversations) { conversation in
                        Button {
                            chat = conversation
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(conversation.otherUser.displayName)
                                    .font(.headline)
                                Text(conversation.lastMessage?.body ?? "No messages yet")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }

            Section("Shared activity") {
                if social.activities.isEmpty {
                    Text("Share a finished workout from the journal, or today’s food from the Food tab. Only people you’re connected with can see it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(social.activities) { activity in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(activity.title)
                                .font(.headline)
                            Text(activityLine(activity))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(activity.summary)
                                .font(.subheadline)
                                .lineLimit(4)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .refreshable {
            await social.refresh(account: account)
        }
        .gymBroKeyboardDismiss()
        .gymBroKeyboardToolbar()
    }

    private func personRow(_ person: SocialPerson, role: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(person.displayName)
                    .font(.headline)
                Text(LocalizedStringKey(role))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Chat") {
                Task { await openChat(person) }
            }
            .buttonStyle(.borderless)
        }
        .swipeActions {
            Button("Remove", role: .destructive) {
                Task { await run { await social.removeLink(person.linkId, account: account) } }
            }
        }
    }

    private var trainerBinding: Binding<Bool> {
        Binding(
            get: { account.user?.isTrainer ?? false },
            set: { enabled in
                Task {
                    await run {
                        let message = await account.setTrainer(enabled)
                        if message == nil {
                            await social.refresh(account: account)
                        }
                        return message
                    }
                }
            }
        )
    }

    private func activityLine(_ activity: SharedActivity) -> String {
        let when = WorkoutFormatting.shortDate(activity.performedAt)
        if activity.ownerId == account.user?.id {
            return L10n.text("Shared with \(activity.recipientName) · \(when)")
        }
        return L10n.text("From \(activity.ownerName) · \(when)")
    }

    private func openChat(_ person: SocialPerson) async {
        isWorking = true
        let result = await social.openChat(with: person, account: account)
        isWorking = false
        switch result {
        case .success(let conversation):
            chat = conversation
        case .failure(let error):
            errorMessage = error.localizedDescription
            GymBroHaptics.warning()
        }
    }

    private func run(_ work: () async -> String?) async {
        isWorking = true
        errorMessage = await work()
        isWorking = false
    }
}
