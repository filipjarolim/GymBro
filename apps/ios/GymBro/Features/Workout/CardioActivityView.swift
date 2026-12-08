import SwiftUI

struct CardioActivityView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(LocationTrackingService.self) private var locationService
    @Environment(\.dismiss) private var dismiss

    @State private var showFinishConfirm = false
    @State private var showDiscardConfirm = false

    private var session: WorkoutSession {
        store.activeSession ?? WorkoutSession(name: "Activity", activityKind: .running)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    CardioMetricsHeader(session: session, isPaused: store.isCardioPaused)

                    locationBanner

                    RouteMapView(
                        coordinates: session.route ?? [],
                        interactive: true,
                        showsUserLocation: true,
                        followLatest: true,
                        userCoordinate: locationService.lastLocation?.coordinate
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.horizontal, 20)

                    metricsGrid
                        .padding(.horizontal, 20)

                    controlButtons
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                }
                .padding(.top, 8)
            }
            .scrollIndicators(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle(session.activityKind.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        store.isShowingActiveWorkout = false
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                    }
                    .accessibilityLabel("Minimize")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Finish", systemImage: "checkmark.circle.fill") {
                            showFinishConfirm = true
                        }
                        Button("Discard", systemImage: "trash", role: .destructive) {
                            showDiscardConfirm = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog("Finish activity?", isPresented: $showFinishConfirm) {
                Button("Finish") {
                    store.finishWorkout()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog("Discard activity?", isPresented: $showDiscardConfirm) {
                Button("Discard", role: .destructive) {
                    store.discardActiveWorkout()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var locationBanner: some View {
        switch locationService.authorizationStatus {
        case .denied, .restricted:
            Label("Turn on Location in Settings to draw your route.", systemImage: "location.slash.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .notDetermined:
            Button {
                locationService.requestWhenInUse()
            } label: {
                Label("Allow location to track your route", systemImage: "location.fill")
                    .font(.footnote.weight(.semibold))
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            EmptyView()
        }
    }

    private var metricsGrid: some View {
        HStack(spacing: 12) {
            metricCard(title: "Distance", value: WorkoutFormatting.distance(session.distanceMeters))
            metricCard(title: "Pace", value: WorkoutFormatting.pace(session: session, liveSpeedMps: store.workoutMeta.lastSpeedMps))
        }
    }

    private var controlButtons: some View {
        HStack(spacing: 12) {
            Button {
                store.toggleCardioPause()
            } label: {
                Label(store.isCardioPaused ? "Resume" : "Pause", systemImage: store.isCardioPaused ? "play.fill" : "pause.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.gymBroGlass)

            Button {
                showFinishConfirm = true
            } label: {
                Label("Finish", systemImage: "flag.checkered")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.gymBroGlass)
        }
    }

    private func metricCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }
}

struct CardioMetricsHeader: View {
    let session: WorkoutSession
    let isPaused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Elapsed")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if isPaused {
                    Text("Paused")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.orange.opacity(0.2), in: Capsule())
                        .foregroundStyle(.orange)
                }
            }
            WorkoutElapsedTimerView(startedAt: session.startedAt)
            HStack {
                Text(WorkoutFormatting.distance(session.distanceMeters))
                    .font(.subheadline.weight(.semibold))
                Text("·")
                    .foregroundStyle(.secondary)
                Text(session.activityKind.displayName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .padding(.horizontal, 20)
    }
}
