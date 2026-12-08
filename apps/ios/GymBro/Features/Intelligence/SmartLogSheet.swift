import SwiftUI

enum SmartLogMode {
    case workout
    case food
}

struct SmartLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WorkoutStore.self) private var workouts
    @Environment(FoodDiaryStore.self) private var food

    var mode: SmartLogMode
    var onLogged: () -> Void = {}

    @State private var text = ""
    @State private var isWorking = false
    @State private var message: String?
    @State private var summary = ""
    @State private var workoutDraft: [WorkoutDraftLine] = []
    @State private var foodDraft: [FoodDraftLine] = []
    @State private var showingPreview = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                if showingPreview {
                    previewForm
                } else {
                    composeForm
                }
            }
            .navigationTitle(showingPreview ? L10n.text("Check this") : title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(showingPreview ? L10n.text("Back") : L10n.text("Close")) {
                        if showingPreview {
                            showingPreview = false
                        } else {
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if showingPreview {
                        Button(L10n.text("Log")) { commit() }
                            .fontWeight(.semibold)
                            .disabled(workoutDraft.isEmpty && foodDraft.isEmpty)
                    } else {
                        Button(L10n.text("Read")) { Task { await interpret() } }
                            .fontWeight(.semibold)
                            .disabled(isWorking || trimmed.count < 2 || !GymBroIntelligence.isAvailable)
                    }
                }
            }
            .onAppear { focused = true }
            .task { await GymBroIntelligence.prepareOpenModel() }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var composeForm: some View {
        Group {
            Section {
                TextField(prompt, text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .focused($focused)
                if isWorking {
                    ProgressView(L10n.text("Reading on this iPhone…"))
                }
            } footer: {
                Text(GymBroIntelligence.isAvailable ? footnote : GymBroIntelligence.statusDetail)
            }

            if !chipSuggestions.isEmpty {
                Section(L10n.text("Try")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(chipSuggestions, id: \.self) { chip in
                                Button(chip) {
                                    text = chip
                                    GymBroHaptics.selection()
                                }
                                .buttonStyle(.bordered)
                                .font(.caption.weight(.semibold))
                            }
                        }
                    }
                }
            }

            if let message {
                Section {
                    Text(message)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var previewForm: some View {
        Group {
            if !summary.isEmpty {
                Section {
                    Text(summary)
                        .foregroundStyle(.secondary)
                }
            }

            switch mode {
            case .workout:
                Section {
                    ForEach($workoutDraft) { $line in
                        VStack(alignment: .leading, spacing: 8) {
                            TextField(L10n.text("Exercise"), text: $line.name)
                                .font(.headline)
                            HStack {
                                TextField(L10n.text("kg"), value: $line.weightKg, format: .number)
                                    .keyboardType(.decimalPad)
                                TextField(L10n.text("reps"), value: $line.reps, format: .number)
                                    .keyboardType(.numberPad)
                                TextField(L10n.text("sets"), value: $line.sets, format: .number)
                                    .keyboardType(.numberPad)
                            }
                            .font(.subheadline)
                        }
                    }
                    .onDelete { workoutDraft.remove(atOffsets: $0) }
                } footer: {
                    Text(L10n.text("Swipe a row to drop it. 0 kg means bodyweight."))
                }
            case .food:
                Section {
                    ForEach($foodDraft) { $line in
                        VStack(alignment: .leading, spacing: 8) {
                            TextField(L10n.text("Food"), text: $line.name)
                                .font(.headline)
                            HStack {
                                TextField(L10n.text("g"), value: $line.grams, format: .number)
                                    .keyboardType(.decimalPad)
                                TextField(L10n.text("kcal"), value: $line.calories, format: .number)
                                    .keyboardType(.numberPad)
                                    .disabled(line.stapleID != nil)
                                TextField(L10n.text("protein"), value: $line.protein, format: .number)
                                    .keyboardType(.numberPad)
                                    .disabled(line.stapleID != nil)
                            }
                            .font(.subheadline)
                            HStack {
                                TextField(L10n.text("carbs"), value: $line.carbs, format: .number)
                                    .keyboardType(.numberPad)
                                    .disabled(line.stapleID != nil)
                                TextField(L10n.text("fat"), value: $line.fat, format: .number)
                                    .keyboardType(.numberPad)
                                    .disabled(line.stapleID != nil)
                            }
                            .font(.subheadline)
                            .onChange(of: line.grams) { _, grams in
                                guard let id = line.stapleID, let staple = FoodStaples.staple(id: id) else { return }
                                let portion = FoodStaples.portion(staple, grams: grams)
                                line.calories = portion.calories ?? line.calories
                                line.protein = portion.protein ?? line.protein
                                line.carbs = portion.carbs ?? line.carbs
                                line.fat = portion.fat ?? line.fat
                                line.fiber = portion.fiber ?? line.fiber
                            }
                            if line.stapleID != nil {
                                Button(L10n.text("Local table · edit numbers")) {
                                    line.stapleID = nil
                                }
                                .font(.caption.weight(.semibold))
                            }
                            Picker(L10n.text("Meal"), selection: $line.meal) {
                                ForEach(MealSlot.allCases) { meal in
                                    Text(meal.title).tag(meal)
                                }
                            }
                        }
                    }
                    .onDelete { foodDraft.remove(atOffsets: $0) }
                } footer: {
                    Text(L10n.text("Known foods use the local table and follow the grams. Everything else is an on-device estimate you can edit."))
                }
            }
        }
    }

    private var title: String {
        switch mode {
        case .workout: L10n.text("Log a workout")
        case .food: L10n.text("Log food")
        }
    }

    private var prompt: String {
        switch mode {
        case .workout: L10n.text("Bench 80 kg 5×5, then rows")
        case .food: L10n.text("200 g chicken and rice")
        }
    }

    private var footnote: String {
        switch mode {
        case .workout:
            L10n.text("\(GymBroIntelligence.modelName) reads the sentence. You confirm the sets.")
        case .food:
            L10n.text("\(GymBroIntelligence.modelName) reads the sentence. Known foods use the local table.")
        }
    }

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var chipSuggestions: [String] {
        var seen = Set<String>()
        var chips: [String] = []
        for item in SmartLogMemory.recent(mode) + examples {
            let key = item.lowercased()
            guard seen.insert(key).inserted else { continue }
            chips.append(item)
        }
        return chips
    }

    private var examples: [String] {
        switch mode {
        case .workout:
            [
                L10n.text("Bench 80 kg 5×5"),
                L10n.text("Incline dumbbell press 22 kg 8 reps 3 sets"),
                L10n.text("Squat 100 kg 5×3"),
            ]
        case .food:
            [
                L10n.text("200 g chicken and rice"),
                L10n.text("150 g greek yogurt"),
                L10n.text("2 eggs and toast"),
            ]
        }
    }

    private func interpret() async {
        guard trimmed.count >= 2, !isWorking else { return }
        isWorking = true
        message = nil
        defer { isWorking = false }

        switch mode {
        case .workout:
            guard let parsed = await GymBroIntelligence.parseWorkout(trimmed) else {
                message = L10n.text("Couldn’t read a workout. Try “incline dumbbell press 22 kg 8 reps 3 sets”.")
                return
            }
            summary = parsed.summary
            workoutDraft = parsed.exercises.map {
                WorkoutDraftLine(name: $0.name, weightKg: $0.weightKg, reps: $0.reps, sets: max($0.sets, 1))
            }
        case .food:
            guard let parsed = await GymBroIntelligence.parseFood(trimmed) else {
                message = L10n.text("Couldn’t read food. Try “150 g greek yogurt”.")
                return
            }
            summary = parsed.summary
            foodDraft = parsed.items.map {
                FoodDraftLine(
                    name: $0.name,
                    grams: $0.grams,
                    calories: $0.calories,
                    protein: $0.protein,
                    carbs: $0.carbs,
                    fat: $0.fat,
                    fiber: $0.fiber,
                    meal: MealSlot(rawValue: $0.meal.lowercased()) ?? MealSlot.suggested(),
                    stapleID: FoodStaples.match($0.name)?.id
                )
            }
        }
        showingPreview = true
        GymBroHaptics.selection()
    }

    private func commit() {
        switch mode {
        case .workout:
            let moves = workoutDraft.compactMap { line -> SmartWorkoutMove? in
                let name = line.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard name.count >= 2 else { return nil }
                return SmartWorkoutMove(
                    name: name,
                    weightKg: max(line.weightKg, 0),
                    reps: min(max(line.reps, 1), 50),
                    sets: min(max(line.sets, 1), WorkoutGrounding.maxSets)
                )
            }
            guard !moves.isEmpty else { return }
            workouts.logSmartWorkout(SmartWorkoutParse(exercises: moves, summary: summary))
        case .food:
            let items = foodDraft.compactMap { line -> SmartFoodItem? in
                let name = line.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard name.count >= 2 else { return nil }
                return SmartFoodItem(
                    name: name,
                    grams: line.grams,
                    calories: line.calories,
                    protein: line.protein,
                    carbs: line.carbs,
                    fat: line.fat,
                    fiber: line.fiber,
                    meal: line.meal.rawValue
                )
            }
            guard !items.isEmpty else { return }
            workouts.logSmartFood(items, into: food)
        }
        SmartLogMemory.remember(trimmed, mode: mode)
        GymBroHaptics.success()
        onLogged()
        dismiss()
    }
}

private struct WorkoutDraftLine: Identifiable {
    var id = UUID()
    var name: String
    var weightKg: Double
    var reps: Int
    var sets: Int
}

private struct FoodDraftLine: Identifiable {
    var id = UUID()
    var name: String
    var grams: Double
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double
    var meal: MealSlot
    var stapleID: String?
}

struct OnDeviceReviewSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var bodyText = ""
    @State private var isWorking = true
    @State private var generation = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GymBroSpacing.md) {
                    if isWorking && bodyText.isEmpty {
                        ProgressView(L10n.text("Reviewing on this iPhone…"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(bodyText)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    Text(GymBroIntelligence.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(GymBroSpacing.lg)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.text("Week review"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("Again")) { Task { await load() } }
                        .disabled(isWorking)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.text("Done")) { dismiss() }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        UIPasteboard.general.string = bodyText
                        GymBroHaptics.selection()
                    } label: {
                        Label(L10n.text("Copy"), systemImage: "doc.on.doc")
                    }
                    .disabled(bodyText.isEmpty)
                }
            }
            .task { await load() }
        }
        .presentationDetents([.medium, .large])
    }

    private func load() async {
        generation += 1
        let token = generation
        isWorking = true
        await GymBroIntelligence.prepareOpenModel()
        let history = WorkoutPersistence.loadHistory()
        let brief = GymBroIntelligence.athleteBrief(
            streakDays: WorkoutStreakCalculator.streakDays(from: history),
            workoutCount: history.filter(\.isStrengthWorkout).count,
            sessions: history
        )
        let review = await GymBroIntelligence.weekReview(brief: brief)
        guard token == generation else { return }
        if let review {
            bodyText = review
        } else {
            bodyText = GymBroIntelligence.statusDetail
        }
        isWorking = false
    }
}
