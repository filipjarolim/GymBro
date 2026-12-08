import SwiftUI

private enum PaywallPlan: String, CaseIterable, Identifiable {
    case yearly
    case monthly

    var id: String { rawValue }
}

struct PaywallView: View {
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(\.dismiss) private var dismiss
    @Environment(\.gymBroAccent) private var accent
    @Environment(BroPresenceStore.self) private var bro

    @State private var selectedPlan: PaywallPlan = .yearly
    @State private var statusMessage: String?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GymBroSpacing.xxl) {
                    hero
                    freePlanCard
                    proPlanCard
                    planPicker
                    primaryCTA
                    if let statusMessage {
                        Text(statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    footerNote
                }
                .gymBroScreenPadding()
                .padding(.top, GymBroSpacing.sm)
                .padding(.bottom, GymBroSpacing.xxxl)
            }
            .scrollContentBackground(.hidden)
            .background {
                GymBroForestWash()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("Close")) { dismiss() }
                }
                if StoreKitService.shared.isConfigured {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.text("Restore")) {
                        Task { await restore() }
                    }
                    .disabled(isWorking)
                    }
                }
            }
        }
    }

    // MARK: - Sections

    private var hero: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.md) {
            HStack(spacing: GymBroSpacing.md) {
                CubeMascot(size: 44, trick: bro.mood.cubeTrick, interactive: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.text("GymBro"))
                        .font(.title3.weight(.semibold))
                    Text(heroSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Text(L10n.text("Log every session. Keep Bro close. Upgrade only if you want more."))
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroSubtitle: String {
        if entitlements.isPro, entitlements.enforcement {
            return L10n.text("You’re on Pro")
        }
        return L10n.text("Free plan · full logging")
    }

    private var freePlanCard: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.text("Free"))
                    .font(.headline)
                Spacer()
                Text(L10n.text("Forever"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, GymBroSpacing.sm)
                    .padding(.vertical, GymBroSpacing.xxs)
                    .background(Color.primary.opacity(0.06), in: Capsule())
            }

            VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                planLine(L10n.text("Workouts, food, and supplements"))
                planLine(L10n.text("Bro on Home — presence, mood, streak energy"))
                planLine(L10n.text("Journal history for \(freeHistoryLabel)"))
                planLine(L10n.text("\(freeBroMessages) Bro chats each week"))
                planLine(L10n.text("Streak, pulse, and basic stats"))
            }
        }
        .padding(GymBroSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        }
    }

    private var proPlanCard: some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.md) {
            Text(L10n.text("Pro"))
                .font(.headline)

            Text(L10n.text("Same core app — plus room to go deeper."))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                planLine(L10n.text("Higher Bro tip allowance"), emphasized: true)
                planLine(L10n.text("Set levels and weekly charts"), emphasized: true)
                planLine(L10n.text("Full history, no window"), emphasized: true)
            }
        }
        .padding(GymBroSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .fill(accent.opacity(0.08))
        }
        .overlay {
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.panel, style: .continuous)
                .strokeBorder(accent.opacity(0.22), lineWidth: 1)
        }
    }

    private func planLine(_ text: String, emphasized: Bool = false) -> some View {
        HStack(alignment: .top, spacing: GymBroSpacing.sm) {
            Image(systemName: "checkmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(emphasized ? accent : Color.secondary)
                .frame(width: 16, height: 18)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary.opacity(emphasized ? 1 : 0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var planPicker: some View {
        VStack(spacing: GymBroSpacing.sm) {
            planOption(
                plan: .yearly,
                title: L10n.text("Yearly"),
                detail: L10n.text("Best value · billed once a year")
            )
            planOption(
                plan: .monthly,
                title: L10n.text("Monthly"),
                detail: L10n.text("Flexible · cancel anytime")
            )
        }
    }

    private func planOption(plan: PaywallPlan, title: String, detail: String) -> some View {
        let selected = selectedPlan == plan
        return Button {
            selectedPlan = plan
            GymBroHaptics.selection()
        } label: {
            HStack(spacing: GymBroSpacing.md) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? accent : Color.secondary.opacity(0.55))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(GymBroSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                    .fill(Color.primary.opacity(selected ? 0.05 : 0.03))
            }
            .overlay {
                RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                    .strokeBorder(selected ? accent.opacity(0.45) : Color.primary.opacity(0.06), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selectedPlan)
    }

    private var primaryCTA: some View {
        VStack(spacing: GymBroSpacing.sm) {
            Button {
                Task { await purchaseComingSoon() }
            } label: {
                Text(ctaTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.gymBroGlass)
            .disabled(isWorking || entitlements.isPro)

            if !entitlements.enforcement {
                Text(L10n.text("Pro isn’t for sale yet — Free already includes full tracking."))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var ctaTitle: String {
        if entitlements.isPro, entitlements.enforcement {
            return L10n.text("You’re on Pro")
        }
        if !entitlements.enforcement {
            return selectedPlan == .yearly
                ? L10n.text("Notify me — Yearly")
                : L10n.text("Notify me — Monthly")
        }
        return selectedPlan == .yearly
            ? L10n.text("Continue with Yearly")
            : L10n.text("Continue with Monthly")
    }

    private var footerNote: some View {
        Text(
            StoreKitService.shared.isConfigured
                ? L10n.text("Tracking stays free. Pro is optional — for deeper Bro tips, charts, and unlimited history.")
                : L10n.text("Tracking stays free. Pro checkout isn’t live yet — Free already covers daily logging.")
        )
            .font(.caption)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var freeHistoryLabel: String {
        let days = entitlements.limit(.historyDays) ?? entitlements.catalogFreeHistoryDays
        return L10n.text("\(days) days")
    }

    private var freeBroMessages: String {
        let cap = entitlements.limit(.broMessagesPerWeek) ?? entitlements.catalogFreeBroMessages
        return "\(cap)"
    }

    // MARK: - Actions

    private func purchaseComingSoon() async {
        isWorking = true
        defer { isWorking = false }
        do {
            _ = try await StoreKitService.shared.loadProducts()
            statusMessage = entitlements.enforcement
                ? L10n.text("Opening the App Store…")
                : L10n.text("We’ll open checkout when Pro launches. You’re good on Free.")
            GymBroHaptics.softImpact()
        } catch {
            statusMessage = error.localizedDescription
            GymBroHaptics.warning()
        }
    }

    private func restore() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await StoreKitService.shared.restore()
            statusMessage = L10n.text("Purchases restored.")
            GymBroHaptics.success()
        } catch {
            statusMessage = error.localizedDescription
            GymBroHaptics.warning()
        }
    }
}

/// Soft gate copy — calm, not salesy.
enum FeatureGate {
    @MainActor
    static func deniedMessage(for entitlement: GymBroEntitlement, store: EntitlementStore) -> String? {
        guard !store.allows(entitlement) else { return nil }
        switch entitlement {
        case .broAIChat:
            return L10n.text("Weekly Bro tips are used up. Logging stays free.")
        case .advancedInsights:
            return L10n.text("Set levels and weekly charts unlock with Pro later. Basic stats stay free.")
        case .unlimitedHistory:
            return L10n.text("You’re in the free history window. Pro will keep everything when it launches.")
        case .dataExport, .cloudSync:
            return L10n.text("That feature isn’t shipping yet — Free still covers daily training.")
        default:
            return L10n.text("That’s a Pro extra — Free still covers daily training.")
        }
    }
}

/// Shared empty-state for soft-locked Pro surfaces.
struct FreemiumLockedPane: View {
    let title: String
    let message: String
    var actionTitle: String = L10n.text("See plans")
    var action: () -> Void

    var body: some View {
        VStack(spacing: GymBroSpacing.lg) {
            Spacer(minLength: GymBroSpacing.xxl)
            VStack(spacing: GymBroSpacing.sm) {
                Text(title)
                    .font(.title3.weight(.semibold))
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
            }
            Button(actionTitle, action: action)
                .buttonStyle(.gymBroGlass)
                .frame(maxWidth: 220)
            Spacer(minLength: GymBroSpacing.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gymBroScreenPadding()
    }
}
