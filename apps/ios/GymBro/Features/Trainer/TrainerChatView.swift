import SwiftUI
import UIKit

struct TrainerChatView: View {
    @Environment(TrainerChatStore.self) private var trainerChat
    @State private var toast: String?

    @State private var showChats = false

    var body: some View {
        TrainerChatThread(toast: $toast)
            .toolbar(.hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .overlay(alignment: .top) {
                BroChatHeader(showChats: $showChats, toast: $toast)
                    .safeAreaPadding(.top)
                    .padding(.top, -18)
            }
            .scrollDismissesKeyboard(.interactively)
            .overlay(alignment: .top) {
                if let toast {
                    Text(toast)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, GymBroSpacing.md)
                        .padding(.vertical, GymBroSpacing.sm)
                        .background(.ultraThinMaterial, in: Capsule())
                        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                        .padding(.top, GymBroSpacing.sm)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(GymBroChatMotion.chrome, value: toast)
            .overlay {
                if showChats {
                    BroChatSidebar(isPresented: $showChats)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .animation(GymBroChatMotion.chrome, value: showChats)
            .task { await GymBroIntelligence.prepareOpenModel() }
    }
}

// MARK: - Chrome

private struct BroChatHeader: View {
    @Environment(TrainerChatStore.self) private var trainerChat
    @Binding var showChats: Bool
    @Binding var toast: String?

    var body: some View {
        GlassEffectContainer(spacing: 22) {
            header
        }
    }

    private var header: some View {
        HStack(spacing: GymBroSpacing.sm) {
            BroGlassIconButton(systemName: "sidebar.left", label: L10n.text("Chats")) {
                showChats = true
            }
            Spacer(minLength: GymBroSpacing.sm)
            VStack(spacing: 2) {
                Text(trainerChat.chatTitle.isEmpty ? L10n.text("New chat") : trainerChat.chatTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(trainerChat.chatTitle.isEmpty ? .secondary : .primary)
                    .lineLimit(1)
                    .contentTransition(.opacity)
                if trainerChat.isBusy {
                    Button {
                        GymBroHaptics.selection()
                        trainerChat.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.caption2.weight(.bold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.text("Stop"))
                }
            }
            .frame(maxWidth: 160)
            Spacer(minLength: GymBroSpacing.sm)
            HStack(spacing: GymBroSpacing.xs) {
                BroChatToolbarMenu(toast: $toast)
                BroGlassIconButton(systemName: "square.and.pencil", label: L10n.text("New chat")) {
                    trainerChat.startNewChat()
                }
            }
        }
        .padding(.horizontal, GymBroSpacing.md)
        .padding(.bottom, GymBroSpacing.sm)
        .animation(GymBroChatMotion.pulse, value: trainerChat.isBusy)
        .animation(GymBroChatMotion.chrome, value: trainerChat.chatTitle)
    }
}

private struct BroGlassIconButton: View {
    var systemName: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title3.weight(.semibold))
                .frame(width: 46, height: 46)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(Text(label))
    }
}

private struct BroChatSidebar: View {
    @Environment(TrainerChatStore.self) private var trainerChat
    @Binding var isPresented: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture { isPresented = false }
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.text("Chats"))
                    .font(.headline)
                    .padding(.horizontal, GymBroSpacing.md)
                    .padding(.top, GymBroSpacing.lg)
                    .padding(.bottom, GymBroSpacing.sm)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(trainerChat.chats) { chat in
                            Button {
                                trainerChat.openChat(chat.id)
                                isPresented = false
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(chat.title.isEmpty ? L10n.text("New chat") : chat.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text(chat.updatedAt, style: .relative)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, GymBroSpacing.sm)
                                .padding(.vertical, GymBroSpacing.sm)
                                .background(
                                    chat.id == trainerChat.activeChatID
                                        ? AnyShapeStyle(Color.primary.opacity(0.08))
                                        : AnyShapeStyle(Color.clear),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, GymBroSpacing.sm)
                }
            }
            .frame(width: 300)
            .frame(maxHeight: .infinity, alignment: .top)
            .background {
                Rectangle()
                    .fill(.regularMaterial)
                    .ignoresSafeArea()
            }
        }
    }
}

private struct BroChatToolbarMenu: View {
    @Environment(TrainerChatStore.self) private var trainerChat
    @Environment(WorkoutStore.self) private var workoutStore
    @Binding var toast: String?
    @State private var confirmClear = false

    var body: some View {
        Menu {
            Button {
                UIPasteboard.general.string = trainerChat.transcript()
                GymBroHaptics.chatCopy()
                presentToast(L10n.text("Copied"))
            } label: {
                Label(L10n.text("Copy chat"), systemImage: "doc.on.doc")
            }
            .disabled(trainerChat.messages.isEmpty)

            ShareLink(item: trainerChat.transcript()) {
                Label(L10n.text("Share chat"), systemImage: "square.and.arrow.up")
            }
            .disabled(trainerChat.messages.isEmpty)

            Button {
                GymBroHaptics.chatChip()
                Task {
                    await trainerChat.askAgain(
                        workoutCount: workoutStore.history.lazy.filter(\.isStrengthWorkout).prefix(250).count,
                        streakDays: workoutStore.snapshot.streakDays,
                        recentLifts: BroChatContext.recentLifts(in: workoutStore)
                    )
                }
            } label: {
                Label(L10n.text("Ask again"), systemImage: "arrow.clockwise")
            }
            .disabled(trainerChat.isBusy || trainerChat.lastUserPrompt == nil)

            if let last = trainerChat.lastUserPrompt {
                Button {
                    UIPasteboard.general.string = last
                    GymBroHaptics.chatCopy()
                    presentToast(L10n.text("Last question copied"))
                } label: {
                    Label(L10n.text("Copy last question"), systemImage: "text.badge.plus")
                }
            }

            Divider()

            Button(role: .destructive) {
                confirmClear = true
            } label: {
                Label(L10n.text("Clear chat"), systemImage: "trash")
            }
            .disabled(!trainerChat.canClear)
        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.semibold))
                .frame(width: 46, height: 46)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(L10n.text("Chat options"))
        .confirmationDialog(
            L10n.text("Clear chat?"),
            isPresented: $confirmClear,
            titleVisibility: .visible
        ) {
            Button(L10n.text("Clear chat"), role: .destructive) {
                trainerChat.clearConversation()
            }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.text("This resets Bro’s thread to the welcome message."))
        }
    }

    private func presentToast(_ text: String) {
        withAnimation(GymBroChatMotion.chrome) { toast = text }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            withAnimation(GymBroChatMotion.chrome) {
                if toast == text { toast = nil }
            }
        }
    }
}

// MARK: - Thread

private struct TrainerChatThread: View {
    @Environment(TrainerChatStore.self) private var trainerChat
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(FoodDiaryStore.self) private var foodDiary
    @Environment(EntitlementStore.self) private var entitlements
    @Binding var toast: String?

    @State private var cachedPrompts: [String] = []
    @State private var followUps: [String] = []
    @State private var hideFollowUpsForCount = 0
    @State private var rows: [TrainerChatRow] = []
    @State private var bottomPinToken = 0
    @State private var scrollPinTask: Task<Void, Never>?
    @State private var showJumpToLatest = false
    @State private var jumpGate = GymBroChatMotion.BottomProximityGate()
    @State private var scrollProxy: ScrollViewProxy?
    @State private var newestMessageID: UUID?
    @State private var replyPulseID: UUID?
    /// Message IDs that already played their insert reveal — prevents LazyVStack recycle re-plays.
    @State private var revealedMessageIDs: Set<UUID> = []
    @State private var scrollPhase: ScrollPhase = .idle
    @State private var lastContainerHeight: CGFloat = 0
    @State private var unreadWhileAway = 0
    @State private var showPaywall = false
    @State private var gateBanner: String?
    private let modelStatus = OpenModelStatus.shared

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: GymBroSpacing.md) {
                    CubeMascot(
                        size: 124,
                        trick: trainerChat.isCoachTyping ? .nod : .idle
                    )
                    .frame(maxWidth: .infinity)
                    contextLine

                    ForEach(rows) { row in
                        if row.showsDaySeparator {
                            daySeparator(for: row.message.createdAt)
                        }
                        TrainerChatBubble(
                            row: row,
                            shouldReveal: row.id == newestMessageID && !revealedMessageIDs.contains(row.id),
                            replyPulse: row.id == replyPulseID,
                            actionsEnabled: !trainerChat.isBusy,
                            onCopied: { presentToast(L10n.text("Copied")) },
                            onRevealFinished: {
                                revealedMessageIDs.insert(row.id)
                            },
                            onStartWorkout: startWorkout,
                            onLogFood: logFood
                        )
                        .id(row.id)
                    }

                    if trainerChat.isCoachTyping {
                        TrainerTypingIndicator()
                            .id("typing")
                            .transition(.opacity.combined(with: .offset(y: 6)))
                    }

                    if trainerChat.showsSuggestions, !cachedPrompts.isEmpty {
                        TrainerSuggestionChips(
                            title: L10n.text("Try asking Bro"),
                            prompts: cachedPrompts
                        ) { prompt in
                            sendPrompt(prompt)
                        }
                        .id("suggestions")
                        .transition(.opacity.combined(with: .offset(y: 8)))
                    } else if showsFollowUpChips {
                        TrainerSuggestionChips(
                            title: L10n.text("Follow up"),
                            prompts: followUps,
                            onDismiss: {
                                GymBroHaptics.selection()
                                withAnimation(GymBroChatMotion.chrome) {
                                    hideFollowUpsForCount = trainerChat.messages.count
                                }
                            }
                        ) { prompt in
                            handleFollowUp(prompt)
                        }
                        .id("follow-ups")
                        .transition(.opacity.combined(with: .offset(y: 8)))
                    }

                    Color.clear
                        .frame(height: GymBroChatMotion.endPad)
                        .id("chat-end")
                }
                .gymBroScreenPadding()
                .padding(.top, 60)
            }
            .defaultScrollAnchor(.bottom)
            .scrollContentBackground(.hidden)
            .onScrollPhaseChange { _, newPhase in
                scrollPhase = newPhase
            }
            .onScrollGeometryChange(for: GymBroChatMotion.ViewportMetrics.self) { geometry in
                GymBroChatMotion.ViewportMetrics(
                    remaining: geometry.contentSize.height
                        - geometry.contentOffset.y
                        - geometry.containerSize.height,
                    containerHeight: geometry.containerSize.height
                )
            } action: { old, metrics in
                // Search-tab chrome shrinks the viewport — keep the latest bubble above the field.
                if old.containerHeight > 0,
                   metrics.containerHeight < old.containerHeight - GymBroChatMotion.containerShrinkThreshold,
                   !showJumpToLatest
                {
                    pinToEndIfNeeded(proxy: proxy, animated: true, force: true)
                }
                lastContainerHeight = metrics.containerHeight

                guard scrollPhase == .idle || scrollPhase == .decelerating else { return }
                var gate = jumpGate
                let away = gate.update(distanceFromBottom: metrics.remaining)
                jumpGate = gate
                guard away != showJumpToLatest else { return }
                withAnimation(GymBroChatMotion.chrome) {
                    showJumpToLatest = away
                    if !away { unreadWhileAway = 0 }
                }
            }
            .onChange(of: trainerChat.messages, initial: true) { oldMessages, messages in
                let previousLast = oldMessages.last?.id
                rows = Self.makeRows(from: messages)
                refreshPromptCaches()
                let liveIDs = Set(messages.map(\.id))
                revealedMessageIDs = revealedMessageIDs.intersection(liveIDs)

                var forcePin = false
                if let last = messages.last, last.id != previousLast {
                    newestMessageID = last.id
                    if last.role == .coach {
                        replyPulseID = last.id
                        if showJumpToLatest {
                            unreadWhileAway += 1
                        }
                    }
                    forcePin = last.role == .user
                    pinToEndIfNeeded(proxy: proxy, animated: true, force: forcePin)
                } else if let last = messages.last, last.id == previousLast {
                    let grew = last.body.count > (oldMessages.last?.body.count ?? 0)
                        || last.blocks.count != (oldMessages.last?.blocks.count ?? 0)
                    if grew {
                        pinToEndIfNeeded(proxy: proxy, animated: false, force: false)
                    }
                }
            }
            .onChange(of: trainerChat.isBusy) { _, busy in
                guard !busy else { return }
                let queued = BroAgentInbox.take()
                if queued.autoStart, let preset = queued.workout, workoutStore.activeSession == nil {
                    workoutStore.beginWorkout(from: preset)
                    presentToast(L10n.text("Workout started"))
                }
                if queued.autoLog, !queued.foods.isEmpty {
                    for entry in queued.foods {
                        foodDiary.log(entry)
                    }
                    GymBroHaptics.success()
                    presentToast(L10n.text("Logged \(queued.foods.count)"))
                }
            }
            .onChange(of: trainerChat.isCoachTyping) { _, typing in
                refreshPromptCaches()
                if typing {
                    pinToEndIfNeeded(proxy: proxy, animated: true, force: false)
                }
            }
            .onAppear {
                scrollProxy = proxy
                rows = Self.makeRows(from: trainerChat.messages)
                revealedMessageIDs = Set(trainerChat.messages.map(\.id))
                refreshPromptCaches()
                // Ease into place — search chrome is still laying out.
                pinToEndIfNeeded(proxy: proxy, animated: true, force: true)
            }
            .onDisappear {
                scrollPinTask?.cancel()
                scrollPinTask = nil
                lastContainerHeight = 0
            }
            .overlay(alignment: .bottomTrailing) {
                if showJumpToLatest {
                    Button {
                        GymBroHaptics.chatNavigate()
                        var gate = jumpGate
                        gate.resetToBottom()
                        jumpGate = gate
                        withAnimation(GymBroChatMotion.chrome) {
                            showJumpToLatest = false
                            unreadWhileAway = 0
                        }
                        pinToEndIfNeeded(proxy: proxy, animated: true, force: true)
                    } label: {
                        HStack(spacing: GymBroSpacing.xs) {
                            Image(systemName: "arrow.down")
                                .font(.subheadline.weight(.bold))
                            if unreadWhileAway > 0 {
                                Text(L10n.text("\(unreadWhileAway) new"))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            } else {
                                Text(L10n.text("Latest"))
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                        .padding(.horizontal, GymBroSpacing.md)
                        .padding(.vertical, GymBroSpacing.sm)
                        .background(.gymBroAccentFill, in: Capsule())
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    }
                    .buttonStyle(ChatPressButtonStyle())
                    .padding(.trailing, GymBroSpacing.xl)
                    .padding(.bottom, GymBroChatMotion.jumpChipBottom)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.92, anchor: .bottomTrailing)),
                            removal: .opacity.combined(with: .scale(scale: 0.96, anchor: .bottomTrailing))
                        )
                    )
                    .sensoryFeedback(.impact(weight: .light), trigger: showJumpToLatest)
                    .accessibilityLabel(
                        unreadWhileAway > 0
                            ? L10n.text("\(unreadWhileAway) new messages")
                            : L10n.text("Latest")
                    )
                }
            }
            .animation(GymBroChatMotion.chrome, value: showJumpToLatest)
            .animation(GymBroChatMotion.insert, value: trainerChat.isCoachTyping)
            .animation(GymBroChatMotion.chrome, value: showsFollowUpChips)
        }
        // Role-aware feedback: send vs reply already fire from the store; keep a light UI echo on count.
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: trainerChat.messages.count)
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let gateBanner {
                Button {
                    showPaywall = true
                } label: {
                    Text(gateBanner)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, GymBroSpacing.lg)
                        .padding(.vertical, GymBroSpacing.sm)
                        .background(.gymBroAccent(opacity: 0.12))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var showsFollowUpChips: Bool {
        trainerChat.showsFollowUps
            && !followUps.isEmpty
            && hideFollowUpsForCount != trainerChat.messages.count
    }

    private var trainedToday: Bool {
        WorkoutAnalytics.trainedToday(in: workoutStore.history)
    }

    private var contextLine: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(contextSummary)
                .font(.caption)
                .foregroundStyle(.secondary)
            if !modelStatus.ready {
                Text(modelStatus.detail ?? GymBroIntelligence.statusDetail)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var contextSummary: String {
        let streak = L10n.text("\(workoutStore.snapshot.streakDays)-day streak")
        let day = trainedToday ? L10n.text("trained today") : L10n.text("rest day")
        if let remaining = entitlements.broMessagesRemaining() {
            return "\(streak) · \(day) · \(L10n.text("\(remaining) left"))"
        }
        return "\(streak) · \(day)"
    }

    private func daySeparator(for date: Date) -> some View {
        HStack(spacing: GymBroSpacing.sm) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 1)
            Text(dayLabel(for: date))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
                .layoutPriority(1)
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 1)
        }
        .padding(.vertical, GymBroSpacing.xxs)
        .accessibilityAddTraits(.isHeader)
    }

    private func dayLabel(for date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return L10n.text("Today") }
        if cal.isDateInYesterday(date) { return L10n.text("Yesterday") }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    private func presentToast(_ text: String) {
        withAnimation(GymBroChatMotion.chrome) { toast = text }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            withAnimation(GymBroChatMotion.chrome) {
                if toast == text { toast = nil }
            }
        }
    }

    private func refreshPromptCaches() {
        if trainerChat.showsSuggestions {
            cachedPrompts = trainerChat.suggestedPrompts(
                workoutCount: strengthWorkoutCount,
                streakDays: workoutStore.snapshot.streakDays
            )
        } else {
            cachedPrompts = []
        }
        followUps = trainerChat.showsFollowUps ? trainerChat.followUpPrompts() : []
    }

    private var strengthWorkoutCount: Int {
        workoutStore.history.lazy.filter(\.isStrengthWorkout).prefix(250).count
    }

    private func sendPrompt(_ prompt: String) {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !trainerChat.isBusy else { return }
        guard entitlements.canSendBroMessage() else {
            presentBroGate()
            return
        }
        gateBanner = nil
        GymBroHaptics.chatChip()
        let streakDays = workoutStore.snapshot.streakDays
        let workoutCount = strengthWorkoutCount
        let lifts = BroChatContext.recentLifts(in: workoutStore)
        Task {
            if await trainerChat.send(text, workoutCount: workoutCount, streakDays: streakDays, recentLifts: lifts) {
                entitlements.noteBroMessageSent()
            }
        }
    }

    private func startWorkout(_ block: TrainerChatBlock) {
        guard let preset = BroCardActions.workoutPreset(from: block) else { return }
        if workoutStore.activeSession != nil {
            presentToast(L10n.text("Finish the open workout first."))
            return
        }
        workoutStore.beginWorkout(from: preset)
    }

    private func logFood(_ block: TrainerChatBlock) {
        let entries = BroCardActions.foodEntries(from: block)
        guard !entries.isEmpty else {
            presentToast(L10n.text("Those foods aren’t in the local table."))
            return
        }
        for entry in entries {
            foodDiary.log(entry)
        }
        GymBroHaptics.success()
        presentToast(L10n.text("Logged \(entries.count)"))
    }

    private func handleFollowUp(_ prompt: String) {
        if prompt == L10n.text("Ask again") {
            guard entitlements.canSendBroMessage() else {
                presentBroGate()
                return
            }
            GymBroHaptics.chatChip()
            Task {
                if await trainerChat.askAgain(
                    workoutCount: strengthWorkoutCount,
                    streakDays: workoutStore.snapshot.streakDays,
                    recentLifts: BroChatContext.recentLifts(in: workoutStore)
                ) {
                    entitlements.noteBroMessageSent()
                }
            }
            return
        }
        sendPrompt(prompt)
    }

    private func presentBroGate() {
        if let denied = FeatureGate.deniedMessage(for: .broAIChat, store: entitlements) {
            gateBanner = denied
        } else if entitlements.broMessagesRemaining() == 0 {
            gateBanner = L10n.text("That’s this week’s free Bro chats. Logging stays open.")
        } else {
            gateBanner = L10n.text("Bro chat is on Pro — Bro on Home stays free.")
        }
        showPaywall = true
        GymBroHaptics.warning()
    }

    /// Coalesced bottom pin.
    /// - Skips while the user is dragging (never fights momentum)
    /// - Cancels in-flight pins (token)
    /// - Animated path: ease → wait for search chrome → ease again (never hard-snap)
    private func pinToEndIfNeeded(proxy: ScrollViewProxy, animated: Bool, force: Bool) {
        guard force || !showJumpToLatest else { return }
        if !force, scrollPhase == .interacting { return }

        scrollPinTask?.cancel()
        bottomPinToken &+= 1
        let token = bottomPinToken

        scrollPinTask = Task { @MainActor in
            await Task.yield()
            guard !Task.isCancelled, token == bottomPinToken else { return }
            pinOnce(proxy: proxy, animated: animated, token: token)

            if animated {
                // Second ease after the search field settles.
                try? await Task.sleep(nanoseconds: GymBroChatMotion.chromeSettleNanos)
                guard !Task.isCancelled, token == bottomPinToken else { return }
                pinOnce(proxy: proxy, animated: true, token: token)
            } else {
                try? await Task.sleep(nanoseconds: 12_000_000)
                guard !Task.isCancelled, token == bottomPinToken else { return }
                pinOnce(proxy: proxy, animated: false, token: token)
            }
        }
    }

    private func pinOnce(proxy: ScrollViewProxy, animated: Bool, token: Int) {
        guard token == bottomPinToken else { return }
        if animated {
            withAnimation(GymBroChatMotion.scrollPin) {
                proxy.scrollTo("chat-end", anchor: .bottom)
            }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                proxy.scrollTo("chat-end", anchor: .bottom)
            }
        }
    }

    private static func makeRows(from messages: [TrainerChatMessage]) -> [TrainerChatRow] {
        let slice = messages.count > 48 ? Array(messages.suffix(48)) : messages
        let calendar = Calendar.current
        var rows: [TrainerChatRow] = []
        rows.reserveCapacity(slice.count)
        for (index, message) in slice.enumerated() {
            let previous = index > 0 ? slice[index - 1] : nil
            let showsAvatar = message.role == .coach
                && (previous == nil || previous?.role != .coach)
            let showsName = showsAvatar || message.role == .user
            let showsTime: Bool = {
                guard let previous else { return true }
                if previous.role != message.role { return true }
                return message.createdAt.timeIntervalSince(previous.createdAt) > 60
            }()
            let showsDaySeparator: Bool = {
                guard let previous else { return true }
                return !calendar.isDate(previous.createdAt, inSameDayAs: message.createdAt)
            }()
            rows.append(
                TrainerChatRow(
                    message: message,
                    showsAvatar: showsAvatar,
                    showsName: showsName,
                    showsTime: showsTime,
                    showsDaySeparator: showsDaySeparator
                )
            )
        }
        return rows
    }
}

// MARK: - Rows

private struct TrainerChatRow: Identifiable, Equatable {
    var id: UUID { message.id }
    let message: TrainerChatMessage
    let showsAvatar: Bool
    let showsName: Bool
    let showsTime: Bool
    let showsDaySeparator: Bool
}

private struct TrainerSuggestionChips: View {
    let title: String
    let prompts: [String]
    var onDismiss: (() -> Void)? = nil
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            HStack {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let onDismiss {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ChatPressButtonStyle())
                    .accessibilityLabel(L10n.text("Hide"))
                }
            }
            FlowLayout(spacing: GymBroSpacing.sm) {
                ForEach(prompts, id: \.self) { prompt in
                    Button {
                        onSelect(prompt)
                    } label: {
                        Text(prompt)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, GymBroSpacing.md)
                            .padding(.vertical, GymBroSpacing.sm)
                            .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(ChatPressButtonStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, GymBroSpacing.xxs)
    }
}

private struct TrainerChatBubble: View {
    let row: TrainerChatRow
    /// One-shot: true only until the parent records this message as revealed.
    var shouldReveal: Bool = false
    var replyPulse: Bool = false
    var actionsEnabled: Bool = true
    var onCopied: (() -> Void)? = nil
    var onRevealFinished: (() -> Void)? = nil
    var onStartWorkout: ((TrainerChatBlock) -> Void)?
    var onLogFood: ((TrainerChatBlock) -> Void)?

    /// Linear progress 0→1; visuals map through smootherstep / easeOutQuart.
    @State private var revealProgress: CGFloat = 1
    @State private var didStartReveal = false
    @State private var pulse = false
    @State private var pulseTask: Task<Void, Never>?
    @State private var revealTask: Task<Void, Never>?

    private var isUser: Bool { row.message.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: GymBroSpacing.sm) {
            if isUser { Spacer(minLength: 48) }

            VStack(alignment: isUser ? .trailing : .leading, spacing: GymBroSpacing.sm) {
                if isUser {
                    Text(row.message.body)
                        .font(.body)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                        .padding(.horizontal, GymBroSpacing.lg)
                        .padding(.vertical, GymBroSpacing.sm + 2)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    if !row.message.body.isEmpty {
                        Text(row.message.body)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !row.message.blocks.isEmpty {
                        BroReplyCards(
                            blocks: row.message.blocks,
                            actionsEnabled: actionsEnabled,
                            onStartWorkout: onStartWorkout,
                            onLogFood: onLogFood
                        )
                    }
                }
                if row.showsTime {
                    Text(WorkoutFormatting.clock(row.message.createdAt))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .contextMenu {
                Button {
                    UIPasteboard.general.string = row.message.plainText
                    GymBroHaptics.chatCopy()
                    onCopied?()
                } label: {
                    Label(L10n.text("Copy"), systemImage: "doc.on.doc")
                }
                ShareLink(item: row.message.plainText) {
                    Label(L10n.text("Share"), systemImage: "square.and.arrow.up")
                }
            }

            if !isUser { Spacer(minLength: 12) }
        }
        .opacity(GymBroChatMotion.bubbleOpacity(progress: revealProgress))
        .offset(y: GymBroChatMotion.bubbleLift(progress: revealProgress))
        .onChange(of: shouldReveal, initial: true) { _, reveal in
            guard reveal, !didStartReveal else {
                if !reveal { revealProgress = 1 }
                return
            }
            didStartReveal = true
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { revealProgress = 0 }
            withAnimation(GymBroChatMotion.insert) {
                revealProgress = 1
            }
            revealTask?.cancel()
            revealTask = Task { @MainActor in
                // Match interpolatingSpring duration so bookkeeping lands after settle.
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                onRevealFinished?()
            }
        }
        .onChange(of: replyPulse, initial: true) { _, shouldPulse in
            guard shouldPulse else { return }
            runPulse(durationMs: 320)
        }
        .onDisappear {
            pulseTask?.cancel()
            revealTask?.cancel()
        }
    }

    private func runPulse(durationMs: UInt64) {
        pulseTask?.cancel()
        withAnimation(GymBroChatMotion.pressDown) { pulse = true }
        pulseTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(durationMs))
            guard !Task.isCancelled else { return }
            withAnimation(GymBroChatMotion.pulse) { pulse = false }
        }
    }
}

private struct TrainerTypingIndicator: View {
    var body: some View {
        HStack(spacing: GymBroSpacing.sm) {
            ProgressView()
                .controlSize(.small)
            Text(L10n.text("Bro is writing"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .accessibilityLabel(L10n.text("Bro is typing"))
    }
}

enum BroChatContext {
    @MainActor
    static func recentLifts(in store: WorkoutStore) -> [String] {
        Array(
            store.history
                .filter(\.isStrengthWorkout)
                .prefix(1)
                .flatMap(\.exercises)
                .prefix(6)
                .map(\.name)
        )
    }
}

/// Asymmetric press: fast down, softer up — no shared spring fighting release.
private struct ChatPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(GymBroChatMotion.pressScale(isPressed: configuration.isPressed))
            .opacity(GymBroChatMotion.pressOpacity(isPressed: configuration.isPressed))
            .animation(
                configuration.isPressed ? GymBroChatMotion.pressDown : GymBroChatMotion.pressUp,
                value: configuration.isPressed
            )
    }
}
