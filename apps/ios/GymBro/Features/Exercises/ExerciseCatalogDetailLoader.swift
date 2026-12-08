import SwiftUI

struct ExerciseCatalogDetailLoader: View {
    let wgerID: Int
    let fallbackName: String
    let mode: ExerciseCatalogDetailView.Mode

    @State private var exercise: WgerExerciseInfo?
    @State private var loadError: String?

    var body: some View {
        Group {
            if let exercise {
                ExerciseCatalogDetailView(exercise: exercise, mode: mode)
            } else if let loadError {
                GymBroFailureState(title: "Couldn’t load exercise", message: loadError)
            } else {
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            exercise = try await WgerAPI.shared.fetchExercise(id: wgerID)
        } catch {
            loadError = error.localizedDescription
        }
    }
}
