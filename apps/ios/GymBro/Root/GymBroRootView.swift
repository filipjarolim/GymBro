import SwiftUI
import UIKit

struct GymBroRootView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(TrainerChatStore.self) private var trainerChat
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(AppTourController.self) private var tour
    @Environment(GymBroTheme.self) private var theme
    @State private var selectedTab: GymBroTab = .home
    @State private var trainerDraft = ""
    @State private var showBroPaywall = false
    /// Search tab stays presented so the separated navbar remains. The cross only drops the keyboard.
    @State private var broSearchPresented = true
    /// While this is in the future, a search-cancel must not leave Bro.
    @State private var stayOnBroUntil: Date?

    var body: some View {
        TabView(selection: animatedTabSelection) {
            Tab("Home", systemImage: GymBroIcon.home, value: GymBroTab.home) {
                NavigationStack {
                    HomeView()
                }
                .gymBroTabEnter(tab: GymBroTab.home, selection: selectedTab)
            }

            Tab("Journal", systemImage: GymBroIcon.journal, value: GymBroTab.journal) {
                NavigationStack {
                    ActivityJournalView()
                        .gymBroForestChrome()
                }
                .gymBroTabEnter(tab: GymBroTab.journal, selection: selectedTab)
            }

            Tab("Food", systemImage: GymBroIcon.food, value: GymBroTab.food) {
                NavigationStack {
                    FoodView()
                        .gymBroForestChrome()
                }
                .gymBroTabEnter(tab: GymBroTab.food, selection: selectedTab)
            }

            Tab("You", systemImage: GymBroIcon.profile, value: GymBroTab.profile) {
                NavigationStack {
                    ProfileView()
                        .gymBroRootNavigationTitle("You")
                        .gymBroForestChrome()
                }
                .gymBroTabEnter(tab: GymBroTab.profile, selection: selectedTab)
            }

            Tab("Bro", systemImage: GymBroIcon.bro, value: GymBroTab.trainer, role: .search) {
                NavigationStack {
                    TrainerChatView()
                        .gymBroForestChrome(
                            topStrength: 0.7,
                            bottomStrength: 0.96,
                            topExtra: 108,
                            bottomExtra: 72
                        )
                }
                .searchable(
                    text: $trainerDraft,
                    isPresented: $broSearchPresented,
                    prompt: Text(L10n.text("Message Bro"))
                )
                .onSubmit(of: .search) {
                    sendTrainerMessage(trainerDraft)
                }
                .submitLabel(.send)
                .background {
                    TrainerSearchKeyboardConfigurator(
                        isActive: selectedTab == .trainer,
                        allowsFocus: stayOnBroUntil.map { $0 <= .now } ?? true,
                        onCommit: sendTrainerMessage,
                        onDraftChange: { trainerDraft = $0 },
                        onDismissKeyboard: holdBroTab
                    )
                }
            }
        }
        .background {
            ZStack {
                GymBroMainTabSwipe(selection: $selectedTab)
                BroSearchGlassHider(selection: selectedTab)
            }
        }
        .tabViewSearchActivation(.searchTabSelection)
        .onChange(of: broSearchPresented) { _, presented in
            guard !presented, selectedTab == .trainer else { return }
            holdBroTab()
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                broSearchPresented = true
            }
            resignBroKeyboard()
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // Let liquid glass + our chrome fades blend — opaque tab fill made a hard cut.
        .toolbarBackground(.hidden, for: .tabBar)
        .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.openBroTab)) { _ in
            selectTab(.trainer)
            GymBroHaptics.selection()
        }
        .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.openFoodTab)) { note in
            selectTab(.food)
            if note.userInfo?[GymBroNotifications.UserInfoKey.foodSection] as? String == "supplements" {
                // Deliver after Food tab is selected so FoodView is mounted.
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: GymBroNotifications.openSupplements, object: nil)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.openJournalTab)) { _ in
            selectTab(.journal)
        }
        .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.beginQuickWorkout)) { notification in
            let name = notification.userInfo?["name"] as? String ?? L10n.text("Quick workout")
            store.beginWorkout(named: name)
        }
        .onChange(of: tour.selectedTab) { _, tab in
            guard tour.isActive else { return }
            selectTab(tab)
        }
        .task {
            await GymBroIntelligence.prepareOpenModel()
        }
        .onAppear {
            tour.startIfNeeded()
            BroAppIcon.apply(sex: theme.sex)
        }
        .onChange(of: theme.sex) { _, sex in
            BroAppIcon.apply(sex: sex)
        }
        .overlay(alignment: .bottomTrailing) {
            if selectedTab != .trainer {
                BroMarshmallowTabButton {
                    selectTab(.trainer)
                }
                .transition(.opacity.combined(with: .offset(y: 16)))
            }
        }
        .animation(GymBroMotion.tab, value: selectedTab)
        .overlay {
            if tour.isActive {
                AppTourOverlay()
                    .transition(
                        .opacity
                            .combined(with: .scale(0.98, anchor: .bottom))
                            .combined(with: .offset(y: 12))
                    )
                    .zIndex(100)
            }
        }
        .fullScreenCover(isPresented: activeWorkoutPresented) {
            ActiveWorkoutView()
        }
        .sheet(isPresented: $showBroPaywall) {
            PaywallView()
        }
        .sensoryFeedback(.success, trigger: store.actionTick)
        .sensoryFeedback(.selection, trigger: selectedTab)
        // Don’t bind a global spring to selectedTab — it cascaded into Bro search chrome and felt messy.
        .animation(GymBroMotion.tab, value: store.isRestActive)
        .animation(GymBroMotion.tour, value: tour.isActive)
    }

    private func holdBroTab() {
        stayOnBroUntil = Date().addingTimeInterval(0.45)
    }

    private func resignBroKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(90))
            guard selectedTab == .trainer else { return }
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }

    private func sendTrainerMessage(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !trainerChat.isBusy else { return }
        guard entitlements.canSendBroMessage() else {
            showBroPaywall = true
            GymBroHaptics.warning()
            return
        }
        trainerDraft = ""
        let workoutCount = store.history.lazy.filter(\.isStrengthWorkout).prefix(250).count
        let streakDays = store.snapshot.streakDays
        let lifts = BroChatContext.recentLifts(in: store)
        Task {
            if await trainerChat.send(
                text,
                workoutCount: workoutCount,
                streakDays: streakDays,
                recentLifts: lifts
            ) {
                entitlements.noteBroMessageSent()
            }
        }
    }

    private func selectTab(_ newTab: GymBroTab) {
        // The search cross tries to restore the previous tab. Stay on Bro; the keyboard is already down.
        let resolved: GymBroTab
        if newTab != .trainer, let until = stayOnBroUntil, until > .now {
            resolved = .trainer
        } else {
            resolved = newTab
            if newTab == .trainer {
                broSearchPresented = true
            }
        }
        // Instant selection — animating this also animates nav/safe-area chrome
        // and makes the Dynamic Island strip fill in while content jumps up.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            selectedTab = resolved
            if tour.isActive {
                tour.selectedTab = resolved
            }
        }
    }

    private var animatedTabSelection: Binding<GymBroTab> {
        Binding(
            get: { selectedTab },
            set: { newTab in
                selectTab(newTab)
            }
        )
    }

    private var activeWorkoutPresented: Binding<Bool> {
        Binding(
            get: { store.isShowingActiveWorkout && store.hasActiveWorkout },
            set: { store.isShowingActiveWorkout = $0 }
        )
    }
}

enum GymBroTab: Hashable {
    case home
    case journal
    case food
    case profile
    case trainer
}
