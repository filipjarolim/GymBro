import SwiftUI
import UIKit

struct ProfileView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AccountSession.self) private var account
    @Environment(GymBroTheme.self) private var theme
    @Environment(LanguageStore.self) private var language
    @Environment(AppTourController.self) private var tour
    @Environment(EntitlementStore.self) private var entitlements
    @AppStorage("gymbro.reminders.enabled") private var remindersEnabled = false
    @State private var showPaywall = false
    private var health = HealthKitService.shared

    var body: some View {
        @Bindable var store = store

        List {
            Section {
                Button {
                    showPaywall = true
                } label: {
                    HStack(spacing: GymBroSpacing.md) {
                        CubeMascot(size: 48, interactive: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.text("Membership"))
                                .foregroundStyle(.primary)
                            Text(entitlements.membershipBlurb)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text(entitlements.tierLabel)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                NavigationLink {
                    AccountManagementView()
                } label: {
                    LabeledContent("Account") {
                        Text(account.user?.displayName ?? "On this device only")
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                NavigationLink {
                    PeopleView()
                        .navigationTitle("People")
                        .toolbarTitleDisplayMode(.large)
                } label: {
                    Label("People", systemImage: "person.2.fill")
                }
            }

            Section {
                NavigationLink {
                    BroBlobCustomizeView()
                } label: {
                    HStack(spacing: GymBroSpacing.md) {
                        CubeMascot(size: 44, interactive: false)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.text("Bro"))
                            Text(L10n.text(key: theme.blobTint.title))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                NavigationLink {
                    Stage3DGalleryView()
                } label: {
                    Label("3D stage", systemImage: "cube.transparent")
                }
                AthleteSexChoice(selection: theme.sex, layout: .inline) { theme.select($0) }
                Picker("Appearance", selection: Bindable(theme).appearance) {
                    ForEach(GymBroAppearance.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.menu)
                Picker("Language", selection: Bindable(language).preference) {
                    Text("System").tag(AppLanguage.system)
                    ForEach(AppLanguage.shipped) { item in
                        Text(verbatim: item.nativeName).tag(item)
                    }
                }
                .pickerStyle(.menu)
                Stepper(value: $store.defaultRestSeconds, in: 30 ... 300, step: 15) {
                    Text("\(store.defaultRestSeconds)s between sets")
                        .gymBroAnimatingValue(store.defaultRestSeconds)
                }
                Toggle(isOn: $remindersEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Workout reminders")
                        Text("Mon, Wed, Fri at 6:00 PM")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: remindersEnabled) { _, enabled in
                    if enabled {
                        Task {
                            await WorkoutNotificationScheduler.requestAuthorizationIfNeeded()
                            WorkoutNotificationScheduler.scheduleWorkoutReminder(
                                hour: 18,
                                minute: 0,
                                weekdays: [2, 4, 6]
                            )
                        }
                    } else {
                        WorkoutNotificationScheduler.cancelWorkoutReminders()
                    }
                }
                Button {
                    tour.start(replay: true)
                } label: {
                    Label("Replay app tour", systemImage: "sparkles.rectangle.stack")
                }
            }

            Section {
                if health.isAvailable {
                    if health.isAuthorized {
                        NavigationLink {
                            HealthConnectionView()
                        } label: {
                            LabeledContent("Apple Health") {
                                Text("Connected")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Button("Connect to Health") {
                            Task { await health.requestAuthorization() }
                        }
                    }
                } else {
                    Text("Health not available on this device.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Library") {
                NavigationLink {
                    ExerciseListView()
                        .navigationTitle("Exercises")
                        .toolbarTitleDisplayMode(.large)
                } label: {
                    Label("Exercise library", systemImage: "dumbbell.fill")
                }
            }

            Section {
                NavigationLink {
                    ControlsGuideView()
                } label: {
                    Label("Controls & widgets", systemImage: "slider.horizontal.3")
                }
                NavigationLink {
                    AboutGymBroView()
                } label: {
                    Label("About", systemImage: "info.circle")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .sensoryFeedback(.selection, trigger: theme.sex)
        .sensoryFeedback(.selection, trigger: theme.appearance)
        .sensoryFeedback(.selection, trigger: language.preference)
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }
}

private struct HealthConnectionView: View {
    @Environment(AthletePulse.self) private var pulse
    private var health = HealthKitService.shared

    var body: some View {
        List {
            Section {
                Label("Connected", systemImage: "heart.fill")
                    .foregroundStyle(.pink)
                if let steps = pulse.health.steps {
                    LabeledContent("Steps today") {
                        Text(Int(steps.rounded()).formatted())
                            .monospacedDigit()
                    }
                }
                if let mass = pulse.health.bodyMassKg {
                    LabeledContent("Weight") {
                        Text("\(mass.formatted(.number.precision(.fractionLength(0...1)))) kg")
                            .monospacedDigit()
                    }
                }
                if let energy = pulse.health.activeEnergyKcal {
                    LabeledContent("Active energy") {
                        Text("\(Int(energy.rounded())) kcal")
                            .monospacedDigit()
                    }
                }
                if let protein = pulse.health.dietaryProteinGrams {
                    LabeledContent("Dietary protein") {
                        Text("\(Int(protein.rounded())) g")
                            .monospacedDigit()
                    }
                }
                if let message = health.lastSyncMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("GymBro reads weight, steps, active energy, and dietary protein. It can save finished workouts and protein powder doses you log in Supplements.")
            }

            Section {
                Button("Refresh") {
                    Task { await pulse.refreshHealth() }
                }
                Button("Disconnect Health") {
                    health.disableSync()
                }
            }
        }
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .task {
            await pulse.refreshHealth()
        }
    }
}

private struct ControlsGuideView: View {
    var body: some View {
        List {
            Section {
                Label("Start Workout", systemImage: "play.fill")
                Label("Log Set Menu", systemImage: "list.bullet")
                Label("Log Bilateral Set", systemImage: "circle.fill")
                Label("Log Left Set", systemImage: "l.circle.fill")
                Label("Log Right Set", systemImage: "r.circle.fill")
            } header: {
                Text("Controls")
            } footer: {
                Text("Control Center: Settings → Control Center → tap + under Controls → GymBro. Home Screen: long-press wallpaper → Customize → add Control or widget → GymBro.")
            }

            Section {
                Text("Control Center uses the Log Set Menu App Intent. iOS shows a system list (Bilateral / Left / Right) — built in, no Shortcuts setup.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Label("Live Activity & Dynamic Island", systemImage: "platter.filled.top.and.arrow.up.iphone")
                Label("Widgets & Lock Screen", systemImage: "widget.small")
                Label("Siri Shortcuts", systemImage: "mic.fill")
                Label("Quick Actions", systemImage: "square.grid.2x2")
            } header: {
                Text("Also on this iPhone")
            }
        }
        .navigationTitle("Controls & widgets")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
    }
}

private struct AboutGymBroView: View {
    private var appConfig = AppConfigurationService.shared

    var body: some View {
        List {
            Section("Legal & website") {
                Link("Privacy Policy", destination: GymBroManifest.defaultAPIBaseURL.appending(path: "/privacy"))
                Link("Terms of Use", destination: GymBroManifest.defaultAPIBaseURL.appending(path: "/terms"))
            }

            Section {
                Text("Exercises: wger.de · Packaged food and photos: Open Food Facts · GymBeam products: GymBeam catalog · Generic food: USDA FoodData Central.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text(appConfig.syncStatusLabel)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if appConfig.requiresUpgrade {
                    GymBroErrorBanner(message: "A newer version of GymBro is required.")
                        .listRowBackground(Color.clear)
                }
                Button("Refresh config") {
                    Task { await appConfig.refresh(force: true) }
                }
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
    }
}
