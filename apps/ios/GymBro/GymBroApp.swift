import SwiftUI
import UserNotifications
import WidgetKit

@main
struct GymBroApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var language = LanguageStore.shared
    @State private var store = WorkoutStore()
    @State private var account = AccountSession()
    @State private var social = SocialCenter()
    @State private var foodDiary = FoodDiaryStore()
    @State private var recipeLibrary = RecipeStore()
    @State private var supplements = SupplementStore()
    @State private var pulse = AthletePulse()
    @State private var tour = AppTourController()
    @State private var trainerChat = TrainerChatStore()
    @State private var bro = BroPresenceStore()
    @State private var entitlements = EntitlementStore()
    @State private var theme = GymBroTheme()
    @State private var onboardingCompleted = GymBroUserPreferences.onboardingCompleted
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        AppLanguageController.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if theme.sex == nil {
                    SexSelectionView()
                } else if !onboardingCompleted {
                    OnboardingFlowView {
                        onboardingCompleted = true
                    }
                } else if account.canEnterApp {
                    GymBroRootView()
                } else {
                    LoginView()
                }
            }
            .environment(store)
            .environment(account)
            .environment(social)
            .environment(foodDiary)
            .environment(recipeLibrary)
            .environment(supplements)
            .environment(pulse)
            .environment(tour)
            .environment(trainerChat)
            .environment(bro)
            .environment(entitlements)
            .environment(theme)
            .environment(language)
            .environment(\.locale, language.locale)
            .id(language.layoutID)
            .gymBroTypography()
            .gymBroChrome(for: theme.sex)
            .preferredColorScheme(theme.appearance.colorScheme)
            .animation(GymBroMotion.tab, value: theme.sex)
            .animation(GymBroMotion.phase, value: theme.appearance)
            .animation(GymBroMotion.phase, value: onboardingCompleted)
            .task {
                await GymBroIntelligence.prepareOpenModel()
            }
            .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.workoutDidChange)) { _ in
                store.refreshFromSharedStorage()
                refreshBroPresence()
            }
            .onChange(of: store.actionTick) { _, _ in
                refreshBroPresence()
            }
            .onChange(of: trainerChat.isCoachTyping) { _, typing in
                refreshBroPresence(coachTyping: typing)
            }
            .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.startAppTour)) { _ in
                tour.start(replay: true)
            }
            .onReceive(NotificationCenter.default.publisher(for: GymBroNotifications.openActiveWorkout)) { _ in
                store.resumeActiveWorkout()
            }
            .onOpenURL { url in
                guard url.scheme == "gymbro" else { return }
                // Only allow known hosts — ignore arbitrary path/query deep links.
                switch url.host {
                case "workout":
                    store.resumeActiveWorkout()
                case "bro":
                    NotificationCenter.default.post(name: GymBroNotifications.openBroTab, object: nil)
                case "auth":
                    break // Handled by GoogleSignInCoordinator ASWebAuthenticationSession
                default:
                    break
                }
            }
            .task {
                GymBroIntelligence.prewarm()
                GymBroHaptics.prepare()
                await WorkoutNotificationScheduler.requestAuthorizationIfNeeded()
                await AppConfigurationService.shared.refreshIfNeeded()
                await account.refreshSession()
                await entitlements.refreshIfNeeded(token: account.token)
                if HealthKitService.shared.isAuthorized {
                    await pulse.refreshHealth()
                }
                SupplementReminderScheduler.reschedule(all: supplements.supplements)
                refreshBroPresence()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    store.refreshFromSharedStorage()
                    foodDiary.reload()
                    recipeLibrary.reload()
                    supplements.reload()
                    refreshBroPresence()
                    Task {
                        await entitlements.refreshIfNeeded(token: account.token)
                        if HealthKitService.shared.isAuthorized {
                            await pulse.refreshHealth()
                            refreshBroPresence()
                        }
                    }
                }
            }
            .onChange(of: account.token) { _, token in
                Task { await entitlements.refresh(token: token) }
            }
            .onChange(of: language.layoutID) { _, _ in
                UIApplication.shared.shortcutItems = QuickActions.makeItems()
                WidgetCenter.shared.reloadAllTimelines()
                if UserDefaults.standard.bool(forKey: "gymbro.reminders.enabled") {
                    WorkoutNotificationScheduler.scheduleWorkoutReminder(
                        hour: 18,
                        minute: 0,
                        weekdays: [2, 4, 6]
                    )
                }
            }
        }
    }

    private func refreshBroPresence(coachTyping: Bool? = nil) {
        bro.refresh(
            workouts: store,
            food: foodDiary,
            supplements: supplements,
            pulse: pulse,
            sex: theme.sex,
            coachTyping: coachTyping ?? trainerChat.isCoachTyping
        )
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    private let notificationRouter = SupplementNotificationRouter()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.shortcutItems = QuickActions.makeItems()
        UNUserNotificationCenter.current().delegate = notificationRouter
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = GymBroSceneDelegate.self
        return configuration
    }
}

/// Routes supplement reminder taps into the Food tab. Kept off the main-actor AppDelegate for Swift 6.
final class SupplementNotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = response.notification.request.content.userInfo
        let category = response.notification.request.content.categoryIdentifier
        let action = response.actionIdentifier
        let isSupplements = info[GymBroNotifications.UserInfoKey.foodSection] as? String == "supplements"

        if category == WorkoutNotificationBridge.restCategory,
           WorkoutNotificationBridge.handleRestAction(action)
        {
            completionHandler()
            return
        }

        let opensWorkout = category == WorkoutNotificationBridge.restCategory
            || action == WorkoutNotificationBridge.Action.openWorkout
            || action == UNNotificationDefaultActionIdentifier
            || (info["url"] as? String)?.contains("workout") == true
        DispatchQueue.main.async {
            if isSupplements {
                NotificationCenter.default.post(
                    name: GymBroNotifications.openFoodTab,
                    object: nil,
                    userInfo: [GymBroNotifications.UserInfoKey.foodSection: "supplements"]
                )
            } else if opensWorkout {
                NotificationCenter.default.post(name: GymBroNotifications.openActiveWorkout, object: nil)
            }
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if notification.request.content.categoryIdentifier == WorkoutNotificationBridge.restCategory {
            completionHandler([.banner, .sound, .list])
        } else {
            completionHandler([.banner, .sound])
        }
    }
}

enum QuickActions {
    static func makeItems() -> [UIApplicationShortcutItem] {
        [
            UIApplicationShortcutItem(
                type: "com.gymbro.startWorkout",
                localizedTitle: L10n.text("Start Workout"),
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "play.fill"),
                userInfo: nil
            ),
            UIApplicationShortcutItem(
                type: "com.gymbro.logSetMenu",
                localizedTitle: L10n.text("Log Set"),
                localizedSubtitle: L10n.text("Choose from Menu"),
                icon: UIApplicationShortcutIcon(systemImageName: "plus.circle.fill"),
                userInfo: nil
            ),
        ]
    }

    @discardableResult
    static func handle(_ item: UIApplicationShortcutItem) -> Bool {
        switch item.type {
        case "com.gymbro.startWorkout":
            NotificationCenter.default.post(
                name: GymBroNotifications.beginQuickWorkout,
                object: nil,
                userInfo: ["name": L10n.text("Quick workout")]
            )
        case "com.gymbro.logSetMenu":
            Task {
                do {
                    _ = try await LogSetMenuIntent().perform()
                } catch {
                    await MainActor.run { GymBroHaptics.warning() }
                }
            }
        default:
            break
        }
        return true
    }
}
