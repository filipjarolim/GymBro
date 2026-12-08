import SwiftUI

struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss

    var onPick: (String, Int?, [MuscleGroup], LimbLoad) -> Void

    @State private var path = NavigationPath()
    @State private var tree: ExerciseBrowseTaxonomy.Tree?
    @State private var remoteCatalog: [WgerExerciseInfo] = []
    @State private var flatCatalog: [WgerExerciseInfo] = []
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var recent: [RecentExercisePick] = WorkoutPersistence.loadRecentExercises()
    @State private var customExercises: [CustomExercise] = WorkoutPersistence.loadCustomExercises()
    @State private var frequencyByName: [String: Int] = [:]
    @State private var query = ""
    @State private var showAddCustom = false
    @State private var customDraftName = ""

    private let columns = [
        GridItem(.flexible(), spacing: GymBroSpacing.sm),
        GridItem(.flexible(), spacing: GymBroSpacing.sm),
    ]

    private var recentKeys: Set<String> {
        Set(recent.map { ExerciseCatalogLogic.normalizedNameKey($0.name) })
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        trimmedQuery.count >= 2
    }

    private var searchResults: [WgerExerciseInfo] {
        guard isSearching else { return [] }
        return ExerciseCatalogLogic.rankSearchResults(
            query: trimmedQuery,
            exercises: flatCatalog,
            limit: 40,
            frequencyByName: frequencyByName,
            recentKeys: recentKeys
        )
    }

    private var suggested: [WgerExerciseInfo] {
        let ranked = ExerciseCatalogLogic.smartSorted(
            flatCatalog,
            frequencyByName: frequencyByName,
            recentKeys: recentKeys
        )
        return Array(ranked.prefix(8))
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if isLoading && tree == nil {
                    ProgressView(L10n.text("Loading exercises…"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let loadError, tree == nil {
                    ContentUnavailableView(
                        L10n.text("Couldn’t load exercises"),
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else if isSearching {
                    searchList
                } else {
                    familyRoot
                }
            }
            .navigationTitle(L10n.text("Exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text(L10n.text("Search exercises"))
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("Close")) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        customDraftName = trimmedQuery
                        showAddCustom = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(L10n.text("Add custom exercise"))
                }
            }
            .navigationDestination(for: ExerciseBrowseTaxonomy.Family.self) { family in
                variationList(for: family)
            }
            .navigationDestination(for: VariationRoute.self) { route in
                lateralityStep(route)
            }
            .navigationDestination(for: RecentExercisePick.self) { item in
                lateralityForRecent(item)
            }
            .navigationDestination(for: PendingPick.self) { pick in
                lateralityChoices(
                    title: pick.name,
                    pick: { limb in
                        finish(name: pick.name, wgerID: pick.wgerExerciseID, muscles: pick.muscles, limb: limb)
                    }
                )
                .navigationTitle(L10n.text("Side"))
                .navigationBarTitleDisplayMode(.inline)
            }
            .sheet(isPresented: $showAddCustom) {
                AddCustomExerciseSheet(initialName: customDraftName) { custom in
                    WorkoutPersistence.upsertCustomExercise(custom)
                    customExercises = WorkoutPersistence.loadCustomExercises()
                    rebuildCatalog()
                    path.append(
                        PendingPick(
                            name: custom.name,
                            wgerExerciseID: nil,
                            muscles: custom.muscleGroups
                        )
                    )
                }
            }
            .task { await loadCatalog() }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Search

    private var searchList: some View {
        List {
            if searchResults.isEmpty {
                Section {
                    ContentUnavailableView(
                        L10n.text("No matches"),
                        systemImage: "magnifyingglass",
                        description: Text(L10n.text("Try another name, or add your own."))
                    )
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(searchResults) { exercise in
                        Button {
                            GymBroHaptics.selection()
                            path.append(pending(from: exercise))
                        } label: {
                            exerciseRow(exercise)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section {
                Button {
                    customDraftName = trimmedQuery
                    showAddCustom = true
                } label: {
                    Label(
                        L10n.text("Add “\(trimmedQuery)”"),
                        systemImage: "plus.circle.fill"
                    )
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Step 1: Family

    private var familyRoot: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GymBroSpacing.lg) {
                if !recent.isEmpty {
                    chipSection(title: L10n.text("Recent"), items: recent) { item in
                        path.append(item)
                    }
                }

                if !suggested.isEmpty {
                    VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                        Text(L10n.text("Suggested"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, GymBroSpacing.Screen.horizontal)

                        VStack(spacing: GymBroSpacing.xs) {
                            ForEach(suggested) { exercise in
                                Button {
                                    GymBroHaptics.selection()
                                    path.append(pending(from: exercise))
                                } label: {
                                    exerciseRow(exercise)
                                        .padding(.horizontal, GymBroSpacing.md)
                                        .padding(.vertical, GymBroSpacing.sm)
                                        .background(
                                            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                                                .fill(Color(.secondarySystemGroupedBackground))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, GymBroSpacing.Screen.horizontal)
                    }
                }

                if !customExercises.isEmpty {
                    VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
                        Text(L10n.text("Yours"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, GymBroSpacing.Screen.horizontal)

                        VStack(spacing: GymBroSpacing.xs) {
                            ForEach(customExercises) { custom in
                                Button {
                                    GymBroHaptics.selection()
                                    path.append(
                                        PendingPick(
                                            name: custom.name,
                                            wgerExerciseID: nil,
                                            muscles: custom.muscleGroups
                                        )
                                    )
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(custom.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.primary)
                                            if !custom.muscleGroups.isEmpty {
                                                Text(custom.muscleGroups.map(\.displayName).joined(separator: " · "))
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, GymBroSpacing.md)
                                    .padding(.vertical, GymBroSpacing.sm)
                                    .background(
                                        RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                                            .fill(Color(.secondarySystemGroupedBackground))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, GymBroSpacing.Screen.horizontal)
                    }
                }

                LazyVGrid(columns: columns, spacing: GymBroSpacing.sm) {
                    ForEach(visibleFamilies, id: \.family) { entry in
                        Button {
                            GymBroHaptics.selection()
                            path.append(entry.family)
                        } label: {
                            familyTile(entry.family, count: entry.variations.count)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, GymBroSpacing.Screen.horizontal)
            }
            .padding(.vertical, GymBroSpacing.md)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var visibleFamilies: [(family: ExerciseBrowseTaxonomy.Family, variations: [ExerciseBrowseTaxonomy.Variation])] {
        tree?.families ?? []
    }

    private func chipSection(
        title: String,
        items: [RecentExercisePick],
        action: @escaping (RecentExercisePick) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, GymBroSpacing.Screen.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: GymBroSpacing.sm) {
                    ForEach(items) { item in
                        Button {
                            GymBroHaptics.selection()
                            action(item)
                        } label: {
                            Text(item.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, GymBroSpacing.md)
                                .padding(.vertical, GymBroSpacing.sm)
                                .background(
                                    .quaternary.opacity(0.5),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, GymBroSpacing.Screen.horizontal)
            }
        }
    }

    private func familyTile(_ family: ExerciseBrowseTaxonomy.Family, count: Int) -> some View {
        VStack(alignment: .leading, spacing: GymBroSpacing.sm) {
            Image(systemName: family.systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.gymBroAccent)
                .frame(width: 36, height: 36)
                .background(
                    .gymBroAccent(opacity: 0.12),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            Text(family.title)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(L10n.text("\(count) types"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
        .padding(GymBroSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func exerciseRow(_ exercise: WgerExerciseInfo) -> some View {
        HStack(alignment: .top, spacing: GymBroSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                if !exercise.muscleSummary.isEmpty {
                    Text(exercise.muscleSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .contentShape(Rectangle())
    }

    // MARK: - Step 2: Variation

    private func variationList(for family: ExerciseBrowseTaxonomy.Family) -> some View {
        let variations = tree?.families.first(where: { $0.family == family })?.variations ?? []
        return ScrollView {
            LazyVGrid(columns: columns, spacing: GymBroSpacing.sm) {
                ForEach(variations) { variation in
                    Button {
                        GymBroHaptics.selection()
                        path.append(VariationRoute(family: family, variationKey: variation.key))
                    } label: {
                        VStack(alignment: .leading, spacing: GymBroSpacing.xs) {
                            Text(variation.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(3)
                            if variation.exercises.count > 1 {
                                Text(L10n.text("\(variation.exercises.count) options"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                        .padding(GymBroSpacing.md)
                        .background(
                            RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(GymBroSpacing.Screen.horizontal)
            .padding(.vertical, GymBroSpacing.md)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(family.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Step 3: Laterality

    private func lateralityStep(_ route: VariationRoute) -> some View {
        let variation = tree?
            .families.first(where: { $0.family == route.family })?
            .variations.first(where: { $0.key == route.variationKey })

        return Group {
            if let variation {
                lateralityChoices(
                    title: variation.title,
                    pick: { limb in
                        let exercise = variation.representative
                        finish(
                            name: exercise.displayName,
                            wgerID: persistedWgerID(exercise),
                            muscles: exercise.resolvedMuscleGroups,
                            limb: limb
                        )
                    }
                )
            } else {
                ContentUnavailableView(L10n.text("Missing exercise"), systemImage: "questionmark.circle")
            }
        }
        .navigationTitle(L10n.text("Side"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func lateralityForRecent(_ item: RecentExercisePick) -> some View {
        lateralityChoices(
            title: item.name,
            pick: { limb in
                let muscles = item.wgerExerciseID.map {
                    ExerciseMuscleCache.groups(forWgerExerciseID: $0)
                } ?? []
                finish(name: item.name, wgerID: item.wgerExerciseID, muscles: muscles, limb: limb)
            }
        )
        .navigationTitle(L10n.text("Side"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func lateralityChoices(title: String, pick: @escaping (LimbLoad) -> Void) -> some View {
        VStack(spacing: GymBroSpacing.lg) {
            Text(title)
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
                .padding(.horizontal, GymBroSpacing.xl)

            Text(L10n.text("How will you load it?"))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: GymBroSpacing.sm) {
                lateralityButton(
                    title: L10n.text("Bilateral"),
                    subtitle: L10n.text("Both sides together"),
                    systemImage: "arrow.left.and.right"
                ) {
                    pick(.bilateral)
                }
                lateralityButton(
                    title: L10n.text("Left"),
                    subtitle: L10n.text("Unilateral — left side"),
                    systemImage: "arrow.left"
                ) {
                    pick(.left)
                }
                lateralityButton(
                    title: L10n.text("Right"),
                    subtitle: L10n.text("Unilateral — right side"),
                    systemImage: "arrow.right"
                ) {
                    pick(.right)
                }
            }
            .padding(.horizontal, GymBroSpacing.Screen.horizontal)

            Spacer(minLength: 0)
        }
        .padding(.top, GymBroSpacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private func lateralityButton(
        title: String,
        subtitle: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: GymBroSpacing.md) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.gymBroAccent)
                    .frame(width: 40, height: 40)
                    .background(
                        .gymBroAccent(opacity: 0.12),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(GymBroSpacing.lg)
            .background(
                RoundedRectangle(cornerRadius: GymBroSpacing.Radius.card, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func pending(from exercise: WgerExerciseInfo) -> PendingPick {
        PendingPick(
            name: exercise.displayName,
            wgerExerciseID: persistedWgerID(exercise),
            muscles: exercise.resolvedMuscleGroups
        )
    }

    private func persistedWgerID(_ exercise: WgerExerciseInfo) -> Int? {
        exercise.isLocalCatalogEntry ? nil : exercise.id
    }

    private func finish(name: String, wgerID: Int?, muscles: [MuscleGroup], limb: LimbLoad) {
        GymBroHaptics.selection()
        onPick(name, wgerID, muscles, limb)
        dismiss()
    }

    private func loadCatalog() async {
        guard tree == nil else { return }
        isLoading = true
        loadError = nil
        defer { isLoading = false }

        frequencyByName = ExerciseCatalogFilter.frequencyByName(from: WorkoutPersistence.loadHistory())
        customExercises = WorkoutPersistence.loadCustomExercises()
        recent = WorkoutPersistence.loadRecentExercises()

        do {
            remoteCatalog = try await WgerAPI.shared.loadExerciseCatalog()
            rebuildCatalog()
        } catch {
            // Offline / failed remote — still show curated + custom.
            remoteCatalog = []
            rebuildCatalog()
            if flatCatalog.isEmpty {
                loadError = error.localizedDescription
            }
        }
    }

    private func rebuildCatalog() {
        let merged = ExerciseCatalogFilter.mergeCatalog(remote: remoteCatalog, custom: customExercises)
        flatCatalog = merged
        tree = ExerciseBrowseTaxonomy.buildTree(
            from: merged,
            frequencyByName: frequencyByName,
            recentKeys: recentKeys
        )
    }
}

// MARK: - Custom exercise sheet

private struct AddCustomExerciseSheet: View {
    @Environment(\.dismiss) private var dismiss

    let initialName: String
    var onSave: (CustomExercise) -> Void

    @State private var name: String
    @State private var primaryMuscle: MuscleGroup = .chest

    init(initialName: String, onSave: @escaping (CustomExercise) -> Void) {
        self.initialName = initialName
        self.onSave = onSave
        _name = State(initialValue: initialName)
    }

    private var canSave: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L10n.text("Exercise name"), text: $name)
                        .textInputAutocapitalization(.words)
                }
                Section(L10n.text("Primary muscle")) {
                    Picker(L10n.text("Muscle"), selection: $primaryMuscle) {
                        ForEach(MuscleGroup.allCases) { group in
                            Text(group.displayName).tag(group)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            .navigationTitle(L10n.text("Custom exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.text("Add")) {
                        let custom = CustomExercise(name: name, muscleGroups: [primaryMuscle])
                        onSave(custom)
                        dismiss()
                    }
                    .disabled(!canSave)
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Navigation routes

private struct VariationRoute: Hashable {
    var family: ExerciseBrowseTaxonomy.Family
    var variationKey: String
}

private struct PendingPick: Hashable {
    var name: String
    var wgerExerciseID: Int?
    var muscles: [MuscleGroup]
}

/// Backwards-compatible call sites that ignore laterality.
extension ExercisePickerView {
    init(onPick: @escaping (String, Int?, [MuscleGroup]) -> Void) {
        self.onPick = { name, id, muscles, _ in
            onPick(name, id, muscles)
        }
    }
}
