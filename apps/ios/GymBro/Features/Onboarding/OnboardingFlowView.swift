import SwiftUI
import UserNotifications

struct OnboardingFlowView: View {
    @Environment(SupplementStore.self) private var supplements
    var onFinished: () -> Void

    @State private var page = 0
    @State private var starterKinds: Set<SupplementKind> = [.creatine, .protein]
    @State private var healthMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcomePage.tag(0)
                healthPage.tag(1)
                notificationsPage.tag(2)
                startersPage.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(GymBroMotion.phase, value: page)

            bottomBar
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
                .padding(.top, 12)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: page)
    }

    private var welcomePage: some View {
        onboardingPage(
            title: "Training, food, and Health in one place",
            body: "GymBro links your workouts, meals, and supplement stack. Apple Health fills in weight, steps, and energy when you allow it."
        ) {
            Image(systemName: "circle.grid.cross.fill")
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(.gymBroAccent)
                .symbolEffect(.pulse, options: .repeating)
        }
    }

    private var healthPage: some View {
        onboardingPage(
            title: "Connect Apple Health",
            body: "We read weight, steps, and active energy, and can save finished workouts and protein powder doses. You can change this later in You."
        ) {
            Image(systemName: "heart.fill")
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(.pink)
            if let healthMessage {
                Text(healthMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
        }
    }

    private var notificationsPage: some View {
        onboardingPage(
            title: "Reminders when it matters",
            body: "Allow notifications for rest timers, workout nudges, and the supplement times you set."
        ) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(.gymBroAccent)
        }
    }

    private var startersPage: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Text("Start a simple stack")
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text("Pick what you already take. Doses stay empty of medical advice — you set the amounts.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 48)

            VStack(spacing: 10) {
                ForEach(starterOptions, id: \.self) { kind in
                    Toggle(isOn: binding(for: kind)) {
                        Label(kind.title, systemImage: kind.systemImage)
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private var starterOptions: [SupplementKind] {
        [.creatine, .protein, .multivitamin, .vitaminD, .omega3]
    }

    private func binding(for kind: SupplementKind) -> Binding<Bool> {
        Binding(
            get: { starterKinds.contains(kind) },
            set: { on in
                if on { starterKinds.insert(kind) } else { starterKinds.remove(kind) }
            }
        )
    }

    private func onboardingPage<Glyph: View>(
        title: LocalizedStringKey,
        body: LocalizedStringKey,
        @ViewBuilder glyph: () -> Glyph
    ) -> some View {
        VStack(spacing: 24) {
            Spacer()
            glyph()
            Text(title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if page > 0 {
                Button("Back") {
                    withAnimation(GymBroMotion.phase) { page -= 1 }
                }
                .buttonStyle(.gymBro)
            }
            Spacer()
            Button(primaryTitle) {
                Task { await advance() }
            }
            .buttonStyle(.gymBroGlass)
        }
    }

    private var primaryTitle: String {
        switch page {
        case 0: L10n.text("Continue")
        case 1: L10n.text("Allow Health")
        case 2: L10n.text("Allow notifications")
        default: L10n.text("Get started")
        }
    }

    private func advance() async {
        switch page {
        case 0:
            withAnimation(GymBroMotion.phase) { page = 1 }
        case 1:
            await HealthKitService.shared.requestAuthorization()
            healthMessage = HealthKitService.shared.lastSyncMessage
            withAnimation(GymBroMotion.phase) { page = 2 }
        case 2:
            await WorkoutNotificationScheduler.requestAuthorizationIfNeeded()
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            withAnimation(GymBroMotion.phase) { page = 3 }
        default:
            if !starterKinds.isEmpty {
                supplements.addStarters(starterKinds)
            }
            GymBroUserPreferences.onboardingCompleted = true
            GymBroHaptics.success()
            onFinished()
        }
    }
}
