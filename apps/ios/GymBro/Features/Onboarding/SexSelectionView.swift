import SwiftUI

struct SexSelectionView: View {
    @Environment(GymBroTheme.self) private var theme

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 8) {
                Text(GymBroManifest.productName)
                    .font(.largeTitle.bold())
                Text("GymBro is set up separately for men and women. This sets the accent color for the whole app.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 48)

            AthleteSexChoice(selection: theme.sex) { sex in
                theme.select(sex)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .overlay(alignment: .topTrailing) {
            LanguageMenu()
                .padding(.top, 8)
                .padding(.trailing, 16)
        }
    }
}
