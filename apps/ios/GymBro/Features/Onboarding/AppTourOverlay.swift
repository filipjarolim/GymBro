import SwiftUI

struct AppTourOverlay: View {
    @Environment(AppTourController.self) private var tour
    @Environment(\.gymBroAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var dimOpacity: Double = 0
    @State private var cardAppeared = false
    @State private var iconBounce = false
    @State private var spotlightPulse = false
    @State private var isDismissing = false

    var body: some View {
        ZStack(alignment: .bottom) {
            dimLayer
            tabSpotlight
            card
                .padding(.horizontal, GymBroSpacing.Screen.horizontal)
                .padding(.bottom, GymBroSpacing.xxl)
                .offset(y: cardAppeared ? 0 : 56)
                .opacity(cardAppeared ? 1 : 0)
                .scaleEffect(cardAppeared ? 1 : 0.94, anchor: .bottom)
        }
        .allowsHitTesting(!isDismissing)
        .onAppear(perform: playEnter)
        .onChange(of: tour.step) { _, _ in
            playStepChange()
        }
        .sensoryFeedback(.selection, trigger: tour.step)
    }

    private var dimLayer: some View {
        Rectangle()
            .fill(.black.opacity(dimOpacity))
            .ignoresSafeArea()
            .onTapGesture {
                // Absorb taps so the tour stays focused; no dismiss-on-scrim.
            }
    }

    /// Home, Journal, Food, You. Bro is the separate search tab.
    private static let tabOrder: [GymBroTab] = [.home, .journal, .food, .profile]

    /// Soft glow above the main tab bar. The search tab sits apart, so it is not in this row.
    private var tabSpotlight: some View {
        GeometryReader { geo in
            let index = tabSpotlightIndex
            let count = CGFloat(Self.tabOrder.count)
            let slot = geo.size.width / count
            let x = slot * (CGFloat(index) + 0.5)
            let y = geo.size.height - 28

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            accent.opacity(0.45),
                            accent.opacity(0.12),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 72
                    )
                )
                .frame(width: 140, height: 140)
                .scaleEffect(spotlightPulse && !reduceMotion ? 1.08 : 0.92)
                .opacity(cardAppeared ? 0.9 : 0)
                .position(x: x, y: y)
                .animation(GymBroMotion.tourStep, value: index)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var tabSpotlightIndex: Int {
        Self.tabOrder.firstIndex(of: tour.step.tab) ?? 0
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.lg) {
            HStack(alignment: .center, spacing: GymBroSpacing.md) {
                stepIcon
                VStack(alignment: .leading, spacing: GymBroSpacing.xxs) {
                    Text("Quick tour")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    stepCopy
                }
                Spacer(minLength: 0)
            }

            progressDots

            HStack(spacing: GymBroSpacing.sm) {
                Button("Skip") {
                    dismissTour { tour.skip() }
                }
                .buttonStyle(.gymBro)

                if tour.step != .home {
                    Button {
                        tour.goBack()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.gymBro)
                    .accessibilityLabel(Text("Back"))
                    .transition(.scale.combined(with: .opacity))
                }

                Spacer(minLength: GymBroSpacing.sm)

                Text("\(tour.step.rawValue + 1)/\(AppTourStep.allCases.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(GymBroMotion.tourStep, value: tour.step)

                Button(tour.step == .you ? "Done" : "Next") {
                    if tour.step == .you {
                        dismissTour { tour.advance() }
                    } else {
                        tour.advance()
                    }
                }
                .buttonStyle(.gymBroGlass)
            }
        }
        .padding(GymBroSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.homeCard, style: .continuous)
                .fill(Color(.systemBackground).opacity(0.96))
        }
        .glassEffect(.regular, in: .rect(cornerRadius: GymBroSpacing.Radius.homeCard))
        .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
    }

    private var stepIcon: some View {
        Image(systemName: tour.step.systemImage)
            .font(.title3.weight(.bold))
            .foregroundStyle(accent)
            .frame(width: 48, height: 48)
            .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: GymBroSpacing.Radius.control, style: .continuous))
            .scaleEffect(iconBounce && !reduceMotion ? 1.06 : 1)
            .rotationEffect(.degrees(iconBounce && !reduceMotion ? 2 : 0))
            .id(tour.step)
            .transition(
                .asymmetric(
                    insertion: .scale(scale: 0.7).combined(with: .opacity).combined(with: .offset(x: 12 * CGFloat(tour.stepDirection))),
                    removal: .scale(scale: 0.85).combined(with: .opacity).combined(with: .offset(x: -12 * CGFloat(tour.stepDirection)))
                )
            )
    }

    private var stepCopy: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.xs) {
            Text(tour.step.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
            Text(tour.step.caption)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .id(tour.step)
        .transition(
            .asymmetric(
                insertion: .move(edge: tour.stepDirection >= 0 ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: tour.stepDirection >= 0 ? .leading : .trailing).combined(with: .opacity)
            )
        )
        .animation(GymBroMotion.tourStep, value: tour.step)
    }

    private var progressDots: some View {
        HStack(spacing: GymBroSpacing.xs) {
            ForEach(AppTourStep.allCases) { step in
                let isCurrent = step == tour.step
                let isPast = step.rawValue < tour.step.rawValue
                Capsule()
                    .fill(isCurrent || isPast ? accent : Color.secondary.opacity(0.22))
                    .frame(width: isCurrent ? 22 : 8, height: 8)
                    .animation(GymBroMotion.tourStep, value: tour.step)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(tour.step.rawValue + 1) of \(AppTourStep.allCases.count)"))
    }

    private func playEnter() {
        if reduceMotion {
            dimOpacity = 0.5
            cardAppeared = true
            spotlightPulse = true
            return
        }
        withAnimation(.easeOut(duration: 0.28)) {
            dimOpacity = 0.5
        }
        withAnimation(GymBroMotion.tour.delay(0.04)) {
            cardAppeared = true
        }
        withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true).delay(0.2)) {
            spotlightPulse = true
        }
        playStepChange()
    }

    private func playStepChange() {
        guard !reduceMotion else { return }
        iconBounce = false
        withAnimation(GymBroMotion.logPop) {
            iconBounce = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(GymBroMotion.tourStep) {
                iconBounce = false
            }
        }
    }

    private func dismissTour(_ action: @escaping () -> Void) {
        guard !isDismissing else { return }
        isDismissing = true
        if reduceMotion {
            action()
            return
        }
        withAnimation(GymBroMotion.tour) {
            cardAppeared = false
            dimOpacity = 0
            spotlightPulse = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
            action()
        }
    }
}
