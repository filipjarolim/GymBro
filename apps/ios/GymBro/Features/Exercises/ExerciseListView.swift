import SwiftUI

struct ExerciseListView: View {
    private let pageSize = 40

    @State private var exercises: [WgerExerciseInfo] = []
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var loadError: String?
    @State private var hasMore = true
    @State private var didLoadInitial = false
    @Environment(WorkoutStore.self) private var store

    var body: some View {
        Group {
            if isLoading && exercises.isEmpty {
                ProgressView("Loading wger exercises…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let loadError, exercises.isEmpty {
                GymBroFailureState(title: "Couldn’t load exercises", message: loadError)
            } else {
                List {
                    ForEach(exercises, id: \.id) { exercise in
                        NavigationLink(value: exercise) {
                            ExerciseRow(exercise: exercise)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions {
                            Button("Log set") {
                                store.logSetForExercise(named: exercise.displayName)
                            }
                        }
                        .onAppear {
                            loadNextPageIfNeeded(current: exercise)
                        }
                    }
                    if isLoadingMore {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .navigationDestination(for: WgerExerciseInfo.self) { exercise in
            ExerciseCatalogDetailView(exercise: exercise, mode: .browse)
        }
        .task {
            guard !didLoadInitial else { return }
            didLoadInitial = true
            await loadPage(reset: true)
        }
        .refreshable {
            await loadPage(reset: true)
        }
        .animation(GymBroMotion.cardSwap, value: exercises.count)
        .sensoryFeedback(.impact(weight: .light), trigger: store.actionTick)
    }

    private func loadNextPageIfNeeded(current: WgerExerciseInfo) {
        guard hasMore, !isLoadingMore, !isLoading, current.id == exercises.last?.id else { return }
        Task { await loadPage(reset: false) }
    }

    private func loadPage(reset: Bool) async {
        if reset {
            isLoading = true
            loadError = nil
            hasMore = true
        } else {
            guard hasMore, !isLoadingMore else { return }
            isLoadingMore = true
        }

        defer {
            isLoading = false
            isLoadingMore = false
        }

        let offset = reset ? 0 : exercises.count
        do {
            let page = try await WgerAPI.shared.fetchExercisePage(limit: pageSize, offset: offset)
            if reset {
                exercises = ExerciseCatalogLogic.deduplicated(page.results)
            } else {
                let merged = exercises + page.results
                exercises = ExerciseCatalogLogic.deduplicated(merged)
            }
            hasMore = page.next != nil && !page.results.isEmpty
        } catch {
            if reset {
                loadError = error.localizedDescription
            }
        }
    }
}

struct ExerciseRow: View {
    let exercise: WgerExerciseInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(exercise.displayName)
                .font(.headline)
            HStack(spacing: 8) {
                Text(exercise.category.name)
                if !exercise.muscleSummary.isEmpty {
                    Text("·")
                    Text(exercise.muscleSummary)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
    }
}

