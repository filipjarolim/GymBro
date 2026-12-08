import SwiftUI

struct ChatThreadView: View {
    @Environment(AccountSession.self) private var account
    @Environment(SocialCenter.self) private var social

    let conversation: ConversationSummary

    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var errorMessage: String?
    @State private var isSending = false

    var body: some View {
        VStack(spacing: 0) {
            if let errorMessage {
                GymBroErrorBanner(message: errorMessage)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
            List(messages) { message in
                VStack(alignment: message.senderId == account.user?.id ? .trailing : .leading, spacing: 4) {
                    Text(message.senderId == account.user?.id ? "You" : conversation.otherUser.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(message.body)
                        .frame(maxWidth: .infinity, alignment: message.senderId == account.user?.id ? .trailing : .leading)
                    Text(WorkoutFormatting.clock(message.createdAt))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if messages.isEmpty && errorMessage == nil {
                    ContentUnavailableView(
                        "No messages yet",
                        systemImage: "bubble.left",
                        description: Text(L10n.text("Say hello to \(conversation.otherUser.displayName)."))
                    )
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .navigationTitle(conversation.otherUser.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            HStack(alignment: .bottom, spacing: 12) {
                TextField("Message", text: $draft, axis: .vertical)
                    .lineLimit(1 ... 4)
                    .padding(12)
                    .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 14))
                Button("Send") {
                    Task { await send() }
                }
                .buttonStyle(.gymBroCapsule)
                .disabled(isSending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .gymBroKeyboardDismiss()
        .gymBroKeyboardToolbar()
        .task(id: conversation.id) {
            await load()
        }
        .refreshable {
            await load()
        }
    }

    private func load() async {
        do {
            messages = try await social.messages(conversationID: conversation.id, account: account)
            errorMessage = nil
        } catch CloudAPIError.unauthorized {
            account.signOut()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSending = true
        defer { isSending = false }
        do {
            let message = try await social.send(text, conversationID: conversation.id, account: account)
            draft = ""
            messages.append(message)
            errorMessage = nil
            GymBroHaptics.success()
        } catch CloudAPIError.unauthorized {
            account.signOut()
        } catch {
            errorMessage = error.localizedDescription
            GymBroHaptics.warning()
        }
    }
}
