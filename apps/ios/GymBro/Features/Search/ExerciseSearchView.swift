import SwiftUI

struct ExerciseSearchView: View {
    @State private var query = ""
    @State private var results: [WgerExerciseInfo] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchGeneration = 0
    @Environment(WorkoutStore.self) private var store

    var body: some View {
        List {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                ContentUnavailableView("Search wger", systemImage: "magnifyingglass", description: Text("Type at least 2 characters."))
                    .listRowBackground(Color.clear)
            } else if isSearching && results.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .listRowBackground(Color.clear)
            } else if let searchError, results.isEmpty {
                ContentUnavailableView("Search failed", systemImage: "wifi.exclamationmark", description: Text(searchError))
                    .listRowBackground(Color.clear)
            } else if results.isEmpty {
                ContentUnavailableView("No matches", systemImage: "magnifyingglass", description: Text("Try a name or a muscle, in English or Czech."))
                    .listRowBackground(Color.clear)
            } else {
                ForEach(ExerciseNameGrouping.buckets(from: results)) { bucket in
                    if bucket.exercises.count == 1, let exercise = bucket.exercises.first {
                        NavigationLink(value: exercise) {
                            ExerciseRow(exercise: exercise)
                        }
                        .listRowBackground(Color.clear)
                    } else {
                        DisclosureGroup {
                            ForEach(bucket.exercises) { exercise in
                                NavigationLink(value: exercise) {
                                    ExerciseRow(exercise: exercise)
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bucket.title)
                                    .font(.headline)
                                Text("\(bucket.exercises.count) similar")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            }
        }
        .listStyle(.plain)
        .animation(GymBroMotion.cardSwap, value: results.map(\.id))
        .sensoryFeedback(.selection, trigger: results.first?.id)
        .scrollContentBackground(.hidden)
        .navigationTitle("Search")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Exercise or muscle")
        .navigationDestination(for: WgerExerciseInfo.self) { exercise in
            ExerciseCatalogDetailView(exercise: exercise, mode: .browse)
        }
        .onChange(of: query) { _, newValue in
            searchGeneration += 1
            let generation = searchGeneration
            Task {
                try? await Task.sleep(for: .milliseconds(320))
                guard !Task.isCancelled, generation == searchGeneration else { return }
                await runSearch(newValue, generation: generation)
            }
        }
    }

    private func runSearch(_ text: String, generation: Int) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            searchError = nil
            return
        }
        guard generation == searchGeneration else { return }

        isSearching = true
        searchError = nil
        defer { isSearching = false }

        do {
            let found = try await WgerAPI.shared.searchExercises(matching: trimmed)
            guard generation == searchGeneration else { return }
            results = found
        } catch {
            guard generation == searchGeneration else { return }
            results = []
            searchError = error.localizedDescription
        }
    }
}
