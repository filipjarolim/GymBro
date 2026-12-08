import Foundation
import UIKit

/// What every GymBro model must do. Add a type, then `GymBroModels.use(it)`.
protocol GymBroModel: Sendable {
    var id: String { get }
    var displayName: String { get }
    var isAvailable: Bool { get }
    var supportsPlatePhotos: Bool { get }
    var plateBlockedDetail: String { get }
    /// Shown when `isAvailable` is false.
    var unavailableReason: String? { get }

    func prewarm()
    func text(_ request: GymBroPrompt) async -> String?
    func textStream(_ request: GymBroPrompt) -> AsyncStream<String>
    func parseWorkout(_ text: String, instructions: String) async -> SmartWorkoutParse?
    func parseFood(_ text: String, instructions: String) async -> SmartFoodParse?
    func readPlate(_ image: UIImage, instructions: String) async -> PlateRead?
    func mealIdeas(_ brief: String, instructions: String) async -> MealFitPlan?
    func coachAnswer(_ request: GymBroPrompt) async -> BroCoachAnswer?
    func coachAnswerStream(_ request: GymBroPrompt) -> AsyncStream<BroCoachAnswer>
}

struct BroCoachAnswer: Sendable, Equatable {
    var lead: String
    var blocks: [TrainerChatBlock]
}

struct GymBroPrompt: Sendable {
    var instructions: String
    var prompt: String
}

extension GymBroModel {
    func textStream(_ request: GymBroPrompt) -> AsyncStream<String> {
        AsyncStream { continuation in
            let task = Task {
                if let body = await text(request) {
                    continuation.yield(body)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func prewarm() {}

    func coachAnswer(_ request: GymBroPrompt) async -> BroCoachAnswer? { nil }

    func coachAnswerStream(_ request: GymBroPrompt) -> AsyncStream<BroCoachAnswer> {
        AsyncStream { continuation in
            let task = Task { @MainActor in
                if let answer = await coachAnswer(request) {
                    continuation.yield(answer)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func mealIdeas(_ brief: String, instructions: String) async -> MealFitPlan? { nil }

    var plateBlockedDetail: String { L10n.text("Plate photos aren’t available on this iPhone yet.") }
}

/// The model Bro, smart log, reviews, and plate photos actually call.
@MainActor
enum GymBroModels {
    private static var replacement: (any GymBroModel)?

    static var active: any GymBroModel {
        replacement ?? AppleFoundationModel.shared
    }

    /// Point the app at another model. Pass `nil` to go back to Apple on-device.
    static func use(_ model: (any GymBroModel)?) {
        replacement = model
    }
}

@MainActor
enum GymBroIntelligence {
    static var isAvailable: Bool { GymBroModels.active.isAvailable }
    static var modelName: String { GymBroModels.active.displayName }
    static var supportsPlatePhotos: Bool { GymBroModels.active.supportsPlatePhotos }
    static var plateBlockedDetail: String { GymBroModels.active.plateBlockedDetail }

    static var statusDetail: String {
        if let reason = GymBroModels.active.unavailableReason, !GymBroModels.active.isAvailable {
            return reason
        }
        return L10n.text("Using \(GymBroModels.active.displayName) on this iPhone.")
    }

    static func prewarm() {
        GymBroModels.active.prewarm()
    }

    /// Downloads Qwen the first time Bro, smart log, or the week review is opened. Later opens only warm the weights.
    static func prepareOpenModel() async {
        if #available(iOS 27, *) {
            await OpenWeightBrain.shared.prepare()
        } else {
            prewarm()
        }
    }

    static func coachPrompt(user: String, brief: String, transcript: String) -> GymBroPrompt {
        GymBroPrompt(
            instructions: GymBroPrompts.coach,
            prompt: """
            Athlete on this phone:
            \(brief)

            Recent chat:
            \(transcript.isEmpty ? "(none)" : transcript)

            Athlete: \(user)
            """
        )
    }

    static func coachAnswer(user: String, brief: String, transcript: String) async -> BroCoachAnswer? {
        await GymBroModels.active.coachAnswer(coachPrompt(user: user, brief: brief, transcript: transcript))
    }

    static func coachAnswerStream(user: String, brief: String, transcript: String) -> AsyncStream<BroCoachAnswer> {
        GymBroModels.active.coachAnswerStream(coachPrompt(user: user, brief: brief, transcript: transcript))
    }

    static func weekReview(brief: String) async -> String? {
        await GymBroModels.active.text(
            GymBroPrompt(instructions: GymBroPrompts.review, prompt: brief)
        )
    }

    static func parseWorkout(_ text: String) async -> SmartWorkoutParse? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return nil }
        guard let parsed = await GymBroModels.active.parseWorkout(trimmed, instructions: GymBroPrompts.workout) else {
            return nil
        }
        let moves = WorkoutGrounding.ground(parsed.exercises)
        guard !moves.isEmpty else { return nil }
        return SmartWorkoutParse(exercises: moves, summary: parsed.summary)
    }

    static func parseFood(_ text: String) async -> SmartFoodParse? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return nil }
        let instructions = GymBroPrompts.food + "\n" + AthleteDossier.foodContext()
        guard let parsed = await GymBroModels.active.parseFood(trimmed, instructions: instructions) else {
            return nil
        }
        let items = parsed.items
            .flatMap(FoodStaples.expand)
            .map(FoodStaples.resolve)
            .filter { $0.name.count >= 2 }
        guard !items.isEmpty else { return nil }
        return SmartFoodParse(items: items, summary: parsed.summary)
    }

    static func readPlate(_ image: UIImage, hints: [String] = []) async -> PlateRead? {
        var context = AthleteDossier.foodContext()
        context += " Name a food from this list when one fits: \(FoodStaples.namesForPrompt)."
        if !hints.isEmpty {
            context += " The camera thought the locked food looked like: \(hints.joined(separator: ", ")). Trust the photo when they disagree."
        }
        let instructions = GymBroPrompts.plate + "\n" + context
        guard let plate = await GymBroModels.active.readPlate(image, instructions: instructions) else {
            return nil
        }
        let foods = plate.foods
            .flatMap(FoodStaples.expand)
            .map(FoodStaples.resolve)
            .filter { $0.name.count >= 2 }
        guard !foods.isEmpty else { return nil }
        return PlateRead(foods: foods, summary: plate.summary)
    }

    static func mealIdeas(remainingCalories: Double?, remainingProtein: Double?, eaten: String, meal: String) async -> FoodSuggestions {
        let kcal = remainingCalories.map { "\(Int($0.rounded())) kcal left" } ?? "No calorie goal."
        let protein = remainingProtein.map { "\(Int($0.rounded())) g protein left" } ?? "No protein target."
        let prompt = """
        Next meal: \(meal).
        \(kcal). \(protein).
        Already eaten: \(eaten.isEmpty ? "nothing" : eaten).
        Prefer foods from this list when they fit: \(FoodStaples.namesForPrompt).
        \(AthleteDossier.foodContext())
        """
        if GymBroModels.active.isAvailable,
           let plan = await GymBroModels.active.mealIdeas(prompt, instructions: GymBroPrompts.mealIdeas) {
            let grounded = plan.foods.prefix(6).flatMap { fit -> [SuggestedFood] in
                let name = fit.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard name.count >= 2 else { return [] }
                let why = fit.why.trimmingCharacters(in: .whitespacesAndNewlines)
                return FoodStaples.expand(
                    SmartFoodItem(
                        name: name,
                        grams: fit.grams,
                        calories: fit.calories,
                        protein: fit.protein,
                        carbs: fit.carbs,
                        fat: fit.fat,
                        fiber: 0,
                        meal: meal
                    )
                )
                .map(FoodStaples.resolve)
                .filter { $0.name.count >= 2 }
                .map { item in
                    SuggestedFood(
                        id: "\(item.name)#\(Int(item.grams.rounded()))",
                        name: item.name,
                        grams: item.grams,
                        why: why,
                        nutrients: FoodNutrients(
                            calories: item.calories,
                            protein: item.protein,
                            carbs: item.carbs,
                            fat: item.fat,
                            fiber: item.fiber
                        ),
                        meal: meal
                    )
                }
            }
            let foods = FoodStaples.accepted(grounded, remainingCalories: remainingCalories, avoiding: eaten)
            if !foods.isEmpty {
                return FoodSuggestions(foods: foods, note: plan.note)
            }
        }
        return FoodSuggestions(
            foods: FoodStaples.ideas(
                remainingCalories: remainingCalories,
                remainingProtein: remainingProtein,
                avoiding: eaten,
                meal: meal
            ),
            note: L10n.text("Picked from the local food table to fit what's left.")
        )
    }

    static func athleteBrief(
        streakDays: Int,
        workoutCount: Int,
        sessions: [WorkoutSession]? = nil,
        bodyMassKg: Double? = nil
    ) -> String {
        AthleteDossier.brief(
            streakDays: streakDays,
            workoutCount: workoutCount,
            sessions: sessions,
            bodyMassKg: bodyMassKg
        )
    }
}

/// Facts Bro must use so the reply changes with this athlete, not a generic plan.
enum AthleteDossier {
    static func brief(
        streakDays: Int,
        workoutCount: Int,
        sessions: [WorkoutSession]? = nil,
        bodyMassKg: Double? = nil
    ) -> String {
        let history = (sessions ?? WorkoutPersistence.loadHistory()).filter(\.isStrengthWorkout)
        let calendar = Calendar.current
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        var weeklySets = 0
        var sessionsThisWeek = 0
        var best: [String: Double] = [:]
        var trainedRecently: [String] = []
        for session in history.prefix(24) {
            let when = session.endedAt ?? session.startedAt
            if when >= weekStart {
                sessionsThisWeek += 1
                weeklySets += session.exercises.reduce(0) { $0 + $1.sets.count }
            }
            if Date().timeIntervalSince(when) < 48 * 60 * 60 {
                trainedRecently.append(contentsOf: session.exercises.flatMap(\.muscleGroupRawValues))
            }
            for exercise in session.exercises {
                if let kg = exercise.sets.compactMap(\.weightKg).filter({ $0 > 0 }).max() {
                    best[exercise.name] = max(best[exercise.name] ?? 0, kg)
                }
            }
        }
        let daysSince: Int? = history.first.map { session in
            calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: session.startedAt),
                to: calendar.startOfDay(for: .now)
            ).day ?? 0
        }
        let sex = GymBroUserPreferences.athleteSex
        let stance = stanceLine(
            workoutCount: workoutCount,
            daysSince: daysSince,
            weeklySets: weeklySets,
            sessionsThisWeek: sessionsThisWeek
        )
        let recent = history.prefix(4).map { session in
            let moves = session.exercises.prefix(4).map { entry in
                let top = entry.sets.compactMap(\.weightKg).filter { $0 > 0 }.max()
                let load = top.map { "\(Int($0.rounded()))kg" } ?? ""
                return load.isEmpty ? "\(entry.name) \(entry.sets.count)×" : "\(entry.name) \(entry.sets.count)× \(load)"
            }.joined(separator: ", ")
            return "- \(session.name): \(moves)"
        }.joined(separator: "\n")
        let lifts = best.sorted { $0.value > $1.value }.prefix(5)
            .map { "\($0.key) \(Int($0.value.rounded())) kg" }
            .joined(separator: ", ")
        let todayFoods = FoodPersistence.loadLog().filter { calendar.isDateInToday($0.loggedAt) }
        let kcal = todayFoods.reduce(0) { $0 + ($1.calories ?? 0) }
        let protein = todayFoods.reduce(0) { $0 + ($1.proteinG ?? 0) }
        let foodLine = todayFoods.prefix(6).map { "\($0.name) \(Int($0.grams))g" }.joined(separator: ", ")
        let proteinTarget = AthletePulseMath.suggestedProteinTargetGrams(
            bodyMassKg: bodyMassKg,
            weeklySets: weeklySets,
            sex: sex,
            override: GymBroUserPreferences.proteinTargetOverrideGrams
        )
        var lines = [
            "Status: \(stance)",
            "Sex: \(sex == .woman ? "woman" : sex == .man ? "man" : "unknown"). Streak: \(streakDays) days. Strength workouts logged: \(workoutCount).",
            "This week: \(sessionsThisWeek) sessions, \(weeklySets) sets.",
        ]
        if let daysSince {
            lines.append(daysSince == 0 ? "Trained today." : "Days since last strength session: \(daysSince).")
        } else {
            lines.append("No strength session logged yet.")
        }
        let fresh = Array(Set(trainedRecently)).sorted()
        if !fresh.isEmpty {
            lines.append("Muscles trained in the last 48 hours: \(fresh.joined(separator: ", ")). Do not load these again today.")
        }
        if let bodyMassKg, bodyMassKg > 30 {
            lines.append("Body mass: \(Int(bodyMassKg.rounded())) kg.")
        }
        if let proteinTarget {
            let left = Int((proteinTarget - protein).rounded())
            lines.append("Protein target: \(Int(proteinTarget.rounded())) g (about 1.6–2.2 g/kg). Eaten \(Int(protein.rounded())) g. Left: \(left) g.")
        }
        lines.append("Today's food: \(Int(kcal.rounded())) kcal. \(foodLine.isEmpty ? "Nothing logged." : foodLine)")
        if let goal = FoodPersistence.loadCalorieGoal() {
            lines.append("Calorie goal: \(Int(goal.rounded())) kcal. Left: \(Int((goal - kcal).rounded())) kcal.")
        }
        lines.append("Best recent loads: \(lifts.isEmpty ? "none logged" : lifts). Use these loads. Do not invent heavier ones.")
        lines.append("Recent workouts:\n\(recent.isEmpty ? "(none yet)" : recent)")
        return lines.joined(separator: "\n")
    }

    /// Day context for food text, meal ideas, and plate summaries. Portions in a photo stay visual.
    static func foodContext() -> String {
        let calendar = Calendar.current
        let foods = FoodPersistence.loadLog().filter { calendar.isDateInToday($0.loggedAt) }
        let protein = foods.reduce(0) { $0 + ($1.proteinG ?? 0) }
        let kcal = foods.reduce(0) { $0 + ($1.calories ?? 0) }
        let carbs = foods.reduce(0) { $0 + ($1.carbsG ?? 0) }
        let fat = foods.reduce(0) { $0 + ($1.fatG ?? 0) }
        let eaten = foods.prefix(8).map { "\($0.name) \(Int($0.grams.rounded())) g" }.joined(separator: ", ")
        let history = WorkoutPersistence.loadHistory().filter(\.isStrengthWorkout)
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        var weeklySets = 0
        var sessionsThisWeek = 0
        for session in history.prefix(24) {
            let when = session.endedAt ?? session.startedAt
            if when >= weekStart {
                sessionsThisWeek += 1
                weeklySets += session.exercises.reduce(0) { $0 + $1.sets.count }
            }
        }
        let daysSince: Int? = history.first.map { session in
            calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: session.startedAt),
                to: calendar.startOfDay(for: .now)
            ).day ?? 0
        }
        let sex = GymBroUserPreferences.athleteSex
        let mass: Double? = Thread.isMainThread
            ? MainActor.assumeIsolated { HealthKitService.shared.snapshot.bodyMassKg }
            : nil
        let target = AthletePulseMath.suggestedProteinTargetGrams(
            bodyMassKg: mass,
            weeklySets: weeklySets,
            sex: sex,
            override: GymBroUserPreferences.proteinTargetOverrideGrams
        )
        let stance = stanceLine(
            workoutCount: history.count,
            daysSince: daysSince,
            weeklySets: weeklySets,
            sessionsThisWeek: sessionsThisWeek
        )
        var lines = [
            "Athlete: \(sex == .woman ? "woman" : sex == .man ? "man" : "unknown"). \(stance)",
            "This week: \(sessionsThisWeek) sessions, \(weeklySets) sets.",
            "Assume meal: \(MealSlot.suggested().rawValue).",
        ]
        if let mass, mass > 30 {
            lines.append("Body mass \(Int(mass.rounded())) kg.")
        }
        if let target {
            lines.append("Protein \(Int(protein.rounded())) g of \(Int(target.rounded())) g.")
        } else {
            lines.append("Protein logged today: \(Int(protein.rounded())) g.")
        }
        lines.append("Today \(Int(kcal.rounded())) kcal, \(Int(carbs.rounded())) g carbs, \(Int(fat.rounded())) g fat.")
        if let goal = FoodPersistence.loadCalorieGoal() {
            lines.append("Calorie goal \(Int(goal.rounded())). Left \(Int((goal - kcal).rounded())).")
        }
        lines.append(eaten.isEmpty ? "Nothing else logged today." : "Already eaten: \(eaten).")
        lines.append("A photo's grams come from what is visible. Mention what is left only in the summary. Do not suggest a food that was already eaten unless it is in the photo or the sentence.")
        return lines.joined(separator: " ")
    }

    private static func stanceLine(
        workoutCount: Int,
        daysSince: Int?,
        weeklySets: Int,
        sessionsThisWeek: Int
    ) -> String {
        if workoutCount < 8 {
            return "New lifter. Full body, 2 or 3 days a week, about 6–10 hard sets per muscle this week. Stop with 2 or 3 reps left. Do not test a max."
        }
        if let daysSince, daysSince >= 5 {
            return "Returning after \(daysSince) days off. One shorter session that repeats the last workout at the same loads."
        }
        if weeklySets >= 45 || sessionsThisWeek >= 5 {
            return "Already loaded this week (\(weeklySets) sets, \(sessionsThisWeek) sessions). Do not add volume. Offer rest, or a session about a third shorter."
        }
        return "Steady training. About 10–16 hard sets per muscle per week, each muscle about twice a week. Most sets stop with 1–3 reps left. When they beat a logged load, add a little weight or one rep, not both."
    }
}

enum GymBroPrompts {
    static let coach = """
    You are Bro, a strength coach in GymBro. Answer in the athlete's language. \
    Call training_status and follow its Status line. A new lifter, someone returning, someone already loaded this week, and a steady lifter get different sessions. \
    Evidence you follow: weekly hard sets drive growth more than extra days; about 10 sets per muscle per week is plenty to start and past ~20 the returns shrink; strength still improves far from failure, muscle work wants most sets within 1–3 reps of failure; hit a muscle about twice a week by splitting volume, not by piling it into one day; protein about 1.6–2.2 g per kg. Rest 2–3 minutes on heavy compounds, about 60–90 seconds on smaller lifts. \
    Use only logged loads. If a load is missing, say it is a starting point. \
    Call perform_action when they should leave with a session or a meal the app can start or log. Call lookup_food before nutrition numbers and scale per 100 g to the portion. \
    If a fact is missing, give one sensible default and say so.

    lead: 1 to 3 sentences. The actual answer. No bullets, no markdown, no "as an AI".

    Use common exercise names such as Bench Press, Back Squat, Romanian Deadlift, and Barbell Row.

    cards: zero to three. Add one only when it makes the answer easier to use.
    - workout: they asked what to train or for a session. 4 to 6 rows. label = exercise, value = sets×reps, note = load or rest.
    - exercise: they asked how to do one lift. 3 to 5 rows. label = cue, value = what to do, note = why.
    - food: they asked what to eat. 3 to 5 rows. label = food, value = portion, note = protein or calories. Mark estimates.
    - table: they asked to compare options. label = option, value = the pick, note = why.
    - stats: they asked how they are doing. 3 or 4 rows. label = metric, value = number from the facts, note = one comment.
    - steps: a short sequence. label = step, value = action, note empty.

    Do not repeat the cards inside lead. Leave cards empty for a simple question. No medical diagnosis.
    """

    static let review = """
    You write a short weekly training review for a gym app. Four to six sentences. \
    Mention workouts and food only from the facts given. End with one concrete next step. \
    Do not invent weights, dates, or calories. Reply in the language of the food and workout names when they are Czech, otherwise English.
    """

    static let workout = """
    Turn the athlete's sentence into logged strength sets, one exercise per item. Split "bench and squat" into two items. \
    Use common gym names (Bench Press, Back Squat, Romanian Deadlift). \
    weightKg is kilograms. Convert pounds. 0 means bodyweight. Do not put the weight into sets or reps. \
    reps is per set. sets is how many times to log that same weight and reps, from 1 to 12. \
    If the text is not a workout, return no exercises.
    """

    static let food = """
    Turn the sentence into separate food log items, one food each. Split "chicken and rice" into two items. \
    grams is the portion eaten. A count such as "two eggs" or "3 rice cakes" is pieces, not grams. Amounts may say g, grams, gramů, ml, or kg. \
    calories, protein, carbs, fat, and fiber are for that portion, not per 100 g, and they belong to that food only. \
    Call lookup_food for each food and scale the per-100 g values to the portion. If lookup_food has no record, estimate and keep the numbers realistic. \
    meal is one of: breakfast, lunch, dinner, snack. \
    If the text is not food, return no items. summary is one short confirmation.
    """

    static let plate = """
    You look at a meal photo. Name each visible food as its own item. A burger you can see is bun, patty, and cheese, not one mystery dish. \
    Ignore the plate, table, cutlery, and hands. Estimate the eaten portion, not the package or the pan. \
    A palm of cooked meat is about 100 g. A cupped hand of rice, pasta, or potatoes is about 150 g. One egg is about 50 g. A thumb of oil, butter, or nut butter is about 15 g. \
    Call lookup_food and scale per 100 g to that portion. Use a piece weight for eggs, fruit, or bread. \
    calories, protein, carbs, fat, and fiber are for that food's portion only. \
    meal follows the day context unless the photo is obviously another meal. \
    A dark empty background is the camera mask, not the meal. Read only the food. \
    If the photo is not food, return no foods. summary is one sentence about what you see and, if the day context has it, whether protein is still short. Do not invent foods you cannot see.
    """

    static let mealIdeas = """
    You pick the next thing to eat for someone who trains. \
    Return 2 or 3 single foods, not mixed recipes. The portions together must stay inside the calories that are left. \
    If protein left is high and calories left are low, pick lean protein. If they are already over the goal, suggest one small high-protein snack and say it is extra. \
    Call lookup_food for each food before you set calories, protein, carbs, and fat. Use its typical portion or piece weight. \
    Do not suggest oil, butter, honey, or chocolate. Do not repeat foods already eaten. why is under 12 words. note is one sentence. \
    Reply in the language of the foods already eaten when they are Czech, otherwise English. No medical claims.
    """
}

enum SmartLogMemory {
    private static func key(_ mode: SmartLogMode) -> String {
        switch mode {
        case .workout: "gymbro.smartlog.workout"
        case .food: "gymbro.smartlog.food"
        }
    }

    static func recent(_ mode: SmartLogMode) -> [String] {
        UserDefaults.standard.stringArray(forKey: key(mode)) ?? []
    }

    static func remember(_ raw: String, mode: SmartLogMode) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else { return }
        var items = recent(mode).filter { $0.caseInsensitiveCompare(text) != .orderedSame }
        items.insert(text, at: 0)
        UserDefaults.standard.set(Array(items.prefix(4)), forKey: key(mode))
    }
}
