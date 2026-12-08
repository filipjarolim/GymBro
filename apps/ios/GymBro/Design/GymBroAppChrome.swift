import SwiftUI

/// Shared forest palette — nav chrome and wash share the same top fill
/// so the strip under the Dynamic Island doesn’t read as a separate gap.
enum GymBroForestPalette {
    static let base = Color(.systemGroupedBackground)
    static let canopy = Color(red: 0.72, green: 0.82, blue: 0.70)
}

/// Soft forest wash so non-Home tabs feel like the same product as the Home plate.
struct GymBroForestWash: View {
    @Environment(\.gymBroAccent) private var accent
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let top = colorScheme == .dark ? 0.30 : 0.16
        let mid = colorScheme == .dark ? 0.12 : 0.06
        ZStack {
            Color(.systemGroupedBackground)
            LinearGradient(
                colors: [
                    accent.opacity(top),
                    accent.opacity(mid),
                    Color(.systemGroupedBackground),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}

/// Softens the hard cut where nav / tab bar / search chrome sit over scrolling content.
struct GymBroChromeFades: View {
    var color: Color = Color(.systemGroupedBackground)
    /// Keep these light — heavy washes looked like solid “containers” over lists.
    var topHeight: CGFloat = 56
    var bottomHeight: CGFloat = 88
    var topStrength: Double = 0.55
    var bottomStrength: Double = 0.72
    /// Extra fade above a large bottom inset, so the shadow continues through the search field.
    var bottomExtra: CGFloat = 12
    var topExtra: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let topInset = geo.safeAreaInsets.top
            let bottomInset = geo.safeAreaInsets.bottom
            // A large inset means system chrome already covers that edge.
            // Extend into the content so the fade doesn't stop on top of that chrome.
            let top = topInset > 44 ? topInset + topExtra : topHeight
            let bottom = bottomInset > 44 ? bottomInset + bottomExtra : bottomHeight

            VStack(spacing: 0) {
                LinearGradient(
                    stops: [
                        .init(color: color.opacity(topStrength), location: 0),
                        .init(color: color.opacity(topStrength * 0.35), location: 0.45),
                        .init(color: color.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: top)

                Spacer(minLength: 0)

                LinearGradient(
                    stops: [
                        .init(color: color.opacity(0), location: 0),
                        .init(color: color.opacity(0.2), location: 0.4),
                        .init(color: color.opacity(bottomStrength * 0.55), location: 0.72),
                        .init(color: color.opacity(bottomStrength), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: bottom)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

extension View {
    /// Shared premium background for Journal, Food, Bro, You — plus soft chrome fades.
    func gymBroForestChrome(
        showsFades: Bool = true,
        topStrength: Double = 0.55,
        bottomStrength: Double = 0.72,
        topExtra: CGFloat = 8,
        bottomExtra: CGFloat = 12
    ) -> some View {
        background {
            GymBroForestWash()
        }
        .overlay {
            if showsFades {
                GymBroChromeFades(
                    topStrength: topStrength,
                    bottomStrength: bottomStrength,
                    bottomExtra: bottomExtra,
                    topExtra: topExtra
                )
            }
        }
    }

    /// Extra soft edge fades without changing the background (e.g. Home forest plate).
    func gymBroChromeFades(
        color: Color = Color(.systemGroupedBackground),
        topHeight: CGFloat = 72,
        bottomHeight: CGFloat = 110
    ) -> some View {
        overlay {
            GymBroChromeFades(
                color: color,
                topHeight: topHeight,
                bottomHeight: bottomHeight
            )
        }
    }

    /// Trailing Bro chip that opens the Bro tab.
    func gymBroBroChip(mood: BroMood = .idle) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                BroNavChip(mood: mood) {
                    NotificationCenter.default.post(name: GymBroNotifications.openBroTab, object: nil)
                }
            }
        }
    }
}
