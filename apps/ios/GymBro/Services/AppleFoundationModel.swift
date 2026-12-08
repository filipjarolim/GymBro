import Foundation
import FoundationModels
import os
import UIKit

/// Apple Intelligence on-device model. Free, private, no API key.
struct AppleFoundationModel: GymBroModel {
    static let shared = AppleFoundationModel()

    var id: String { "apple.foundation.ondevice" }
    var displayName: String {
        if #available(iOS 27, *) {
            return OpenModelFit.displayName
        }
        return "Apple Intelligence"
    }

    var isAvailable: Bool {
        if #available(iOS 27, *) {
            if Thread.isMainThread {
                return MainActor.assumeIsolated { OpenModelStatus.shared.ready }
            }
            return OpenModelReady.value
        }
        if case .available = SystemLanguageModel.default.availability {
            return true
        }
        return false
    }

    /// Photos use the system vision model. Qwen is text-only, so a missing download must not block the camera.
    var supportsPlatePhotos: Bool {
        if #available(iOS 27, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        return false
    }

    var plateBlockedDetail: String {
        if #available(iOS 27, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return ""
            case .unavailable(.deviceNotEligible):
                return L10n.text("This iPhone can’t read a plate photo.")
            case .unavailable(.appleIntelligenceNotEnabled):
                return L10n.text("Turn on Apple Intelligence to read plate photos.")
            case .unavailable(.modelNotReady):
                return L10n.text("Apple Intelligence is still downloading. Plate photos wait for that.")
            @unknown default:
                return L10n.text("Plate photos aren’t available on this iPhone yet.")
            }
        }
        return L10n.text("Plate photos aren’t available on this iPhone yet.")
    }

    var unavailableReason: String? {
        if #available(iOS 27, *) {
            guard Thread.isMainThread else { return nil }
            return MainActor.assumeIsolated { OpenModelStatus.shared.detail }
        }
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.deviceNotEligible):
            return L10n.text("This iPhone can’t run the on-device model.")
        case .unavailable(.appleIntelligenceNotEnabled):
            return L10n.text("Turn on Apple Intelligence in Settings.")
        case .unavailable(.modelNotReady):
            return L10n.text("The on-device model is still downloading.")
        @unknown default:
            return L10n.text("The on-device model isn’t available.")
        }
    }

    func prewarm() {
        guard #unavailable(iOS 27) else { return }
        guard isAvailable else { return }
        LanguageModelSession(instructions: GymBroPrompts.coach).prewarm()
        LanguageModelSession(tools: [FoodLookupTool()], instructions: GymBroPrompts.food).prewarm()
    }

    func text(_ request: GymBroPrompt) async -> String? {
        guard isAvailable else { return nil }
        let session = session(instructions: request.instructions, tools: false)
        do {
            let response: LanguageModelSession.Response<String>
            if #available(iOS 27, *), supportsReasoning {
                response = try await session.respond(
                    to: request.prompt,
                    contextOptions: ContextOptions(reasoningLevel: .deep)
                )
            } else {
                response = try await session.respond(to: request.prompt)
            }
            let body = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return body.isEmpty ? nil : body
        } catch {
            return nil
        }
    }

    func textStream(_ request: GymBroPrompt) -> AsyncStream<String> {
        AsyncStream { continuation in
            let task = Task {
                guard isAvailable else {
                    continuation.finish()
                    return
                }
                let session = LanguageModelSession(instructions: request.instructions)
                do {
                    for try await snapshot in session.streamResponse(to: request.prompt) {
                        if Task.isCancelled { break }
                        continuation.yield(snapshot.content)
                    }
                } catch {
                    // Caller falls back when the stream ends empty.
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func parseWorkout(_ text: String, instructions: String) async -> SmartWorkoutParse? {
        guard isAvailable else { return nil }
        guard let parsed = await generate(text, as: SmartWorkoutParse.self, instructions: instructions, tools: false, requireTools: false, deep: false) else {
            return nil
        }
        let moves = parsed.exercises.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !moves.isEmpty else { return nil }
        return SmartWorkoutParse(exercises: moves, summary: parsed.summary)
    }

    func parseFood(_ text: String, instructions: String) async -> SmartFoodParse? {
        guard isAvailable else { return nil }
        guard let parsed = await generate(text, as: SmartFoodParse.self, instructions: instructions, tools: true, requireTools: false, deep: false) else {
            return nil
        }
        let items = parsed.items.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !items.isEmpty else { return nil }
        return SmartFoodParse(items: items, summary: parsed.summary)
    }

    func mealIdeas(_ brief: String, instructions: String) async -> MealFitPlan? {
        guard isAvailable else { return nil }
        guard let plan = await generate(brief, as: MealFitPlan.self, instructions: instructions, tools: true, requireTools: false, deep: false) else {
            return nil
        }
        let foods = plan.foods.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !foods.isEmpty else { return nil }
        return MealFitPlan(foods: Array(foods.prefix(3)), note: plan.note)
    }

    func coachAnswer(_ request: GymBroPrompt) async -> BroCoachAnswer? {
        await GymBroIntelligence.prepareOpenModel()
        guard isAvailable else { return nil }
        guard let draft = await generate(request.prompt, as: BroDraft.self, instructions: request.instructions, tools: true, requireTools: false, deep: true) else {
            return nil
        }
        let blocks = draft.cards.compactMap { card -> TrainerChatBlock? in
            let rows = card.rows.compactMap { row -> TrainerChatFact? in
                let label = row.label.trimmingCharacters(in: .whitespacesAndNewlines)
                let value = row.value.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !label.isEmpty || !value.isEmpty else { return nil }
                return TrainerChatFact(label: label, value: value, note: row.note.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            guard !rows.isEmpty else { return nil }
            let title = card.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return TrainerChatBlock(kind: BroDraftKind.normalize(card.kind), title: title, rows: Array(rows.prefix(6)))
        }
        let lead = draft.lead.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lead.isEmpty || !blocks.isEmpty else { return nil }
        return BroCoachAnswer(lead: lead, blocks: Array(blocks.prefix(3)))
    }

    func coachAnswerStream(_ request: GymBroPrompt) -> AsyncStream<BroCoachAnswer> {
        AsyncStream { continuation in
            let task = Task { @MainActor in
                await GymBroIntelligence.prepareOpenModel()
                guard !Task.isCancelled else {
                    continuation.finish()
                    return
                }
                if await streamDrafts(request, tools: true, continuation: continuation) {
                    continuation.finish()
                    return
                }
                if Task.isCancelled {
                    continuation.finish()
                    return
                }
                if await streamDrafts(request, tools: false, continuation: continuation) {
                    continuation.finish()
                    return
                }
                if Task.isCancelled {
                    continuation.finish()
                    return
                }
                if let text = await plainReply(request) {
                    continuation.yield(BroCoachAnswer(lead: text, blocks: []))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Streams partial cards. Returns true once any answer has been yielded.
    private func streamDrafts(
        _ request: GymBroPrompt,
        tools: Bool,
        continuation: AsyncStream<BroCoachAnswer>.Continuation
    ) async -> Bool {
        let model = session(instructions: request.instructions, tools: tools)
        if #available(iOS 27, *) {
            let level: ContextOptions.ReasoningLevel? = supportsReasoning ? .deep : nil
            let stream = model.streamResponse(
                to: request.prompt,
                generating: BroDraft.self,
                options: GenerationOptions(temperature: 0.6),
                contextOptions: ContextOptions(reasoningLevel: level)
            )
            return await consume(stream, continuation: continuation)
        } else {
            let stream = model.streamResponse(
                to: request.prompt,
                generating: BroDraft.self,
                options: GenerationOptions(samplingMode: .greedy)
            )
            return await consume(stream, continuation: continuation)
        }
    }

    private func consume(
        _ stream: LanguageModelSession.ResponseStream<BroDraft>,
        continuation: AsyncStream<BroCoachAnswer>.Continuation
    ) async -> Bool {
        var yielded = false
        var lastEmit = ContinuousClock.now
        var pending: BroCoachAnswer?
        do {
            for try await snapshot in stream {
                if Task.isCancelled { break }
                guard let answer = BroDraftCodec.answer(from: snapshot.content) else { continue }
                pending = answer
                let due = !yielded || lastEmit.duration(to: .now) > .milliseconds(90)
                if due {
                    continuation.yield(answer)
                    yielded = true
                    pending = nil
                    lastEmit = .now
                }
            }
        } catch {
            NSLog("GYMBRO_MODEL stream failed: %@", String(describing: error))
        }
        if let pending {
            continuation.yield(pending)
            yielded = true
        }
        return yielded
    }

    func readPlate(_ image: UIImage, instructions: String) async -> PlateRead? {
        guard supportsPlatePhotos else { return nil }
        guard #available(iOS 27, *) else { return nil }
        return await readPlateVision(image, instructions: instructions)
    }

    @available(iOS 27, *)
    private func readPlateVision(_ image: UIImage, instructions: String) async -> PlateRead? {
        if let plate = await readPlateOnce(image, instructions: instructions, tools: true) {
            return plate
        }
        return await readPlateOnce(image, instructions: instructions, tools: false)
    }

    @available(iOS 27, *)
    private func readPlateOnce(_ image: UIImage, instructions: String, tools: Bool) async -> PlateRead? {
        let options = GenerationOptions(samplingMode: .greedy)
        let prepared = image.preparedForPlateRead()
        do {
            let response = try await systemSession(instructions: instructions, tools: tools).respond(
                generating: PlateRead.self,
                options: options,
                contextOptions: ContextOptions(reasoningLevel: nil)
            ) {
                "Name each food you can see. Estimate the portion on the plate. A palm of meat is about 100 g, a cupped hand of rice or pasta about 150 g, one egg about 50 g, a thumb of oil about 15 g. Call lookup_food when you know the name."
                Attachment(prepared)
            }
            let items = response.content.foods.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            guard !items.isEmpty else { return nil }
            return PlateRead(foods: items, summary: response.content.summary)
        } catch {
            return nil
        }
    }

    private var supportsReasoning: Bool {
        // Qwen answers inside the schema. A thinking trace fights that grammar and the reply comes back empty.
        false
    }

    private var supportsToolCalling: Bool {
        true
    }

    /// Card streaming can come back empty. A normal reply still uses the loaded weights.
    private func plainReply(_ request: GymBroPrompt) async -> String? {
        let model = session(instructions: request.instructions, tools: false)
        do {
            let response = try await model.respond(
                to: request.prompt,
                options: GenerationOptions(temperature: 0.7)
            )
            let body = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty else { return nil }
            NSLog("GYMBRO_MODEL plain reply")
            return body
        } catch {
            NSLog("GYMBRO_MODEL plain failed: %@", String(describing: error))
            return nil
        }
    }

    private func session(instructions: String, tools: Bool) -> LanguageModelSession {
        if #available(iOS 27, *) {
            let model = OpenWeightBrain.shared.languageModel()
            if tools {
                return LanguageModelSession(
                    model: model,
                    tools: [TrainingStatusTool(), PerformActionTool(), FoodLookupTool()],
                    instructions: instructions
                )
            }
            return LanguageModelSession(model: model, instructions: instructions)
        }
        return systemSession(instructions: instructions, tools: tools)
    }

    /// Plate photos stay on the system vision model. Qwen3 4B is text.
    private func systemSession(instructions: String, tools: Bool) -> LanguageModelSession {
        if tools {
            LanguageModelSession(tools: [FoodLookupTool()], instructions: instructions)
        } else {
            LanguageModelSession(instructions: instructions)
        }
    }

    /// Deep reasoning on iOS 27 when the phone has it. Tools are required for food lookups, then retried without them if that call fails.
    private func generate<T: Generable>(
        _ prompt: String,
        as type: T.Type,
        instructions: String,
        tools: Bool,
        requireTools: Bool,
        deep: Bool
    ) async -> T? {
        if let value = await generateOnce(prompt, as: type, instructions: instructions, tools: tools, requireTools: requireTools && tools, deep: deep) {
            return value
        }
        if tools, let value = await generateOnce(prompt, as: type, instructions: instructions, tools: false, requireTools: false, deep: deep) {
            return value
        }
        guard deep else { return nil }
        return await generateOnce(prompt, as: type, instructions: instructions, tools: false, requireTools: false, deep: false)
    }

    private func generateOnce<T: Generable>(
        _ prompt: String,
        as type: T.Type,
        instructions: String,
        tools: Bool,
        requireTools: Bool,
        deep: Bool
    ) async -> T? {
        let model = session(instructions: instructions, tools: tools)
        do {
            if #available(iOS 27, *) {
                var options = GenerationOptions()
                if !deep {
                    options.samplingMode = .greedy
                }
                if requireTools, supportsToolCalling {
                    options.toolCallingMode = .required
                }
                let level: ContextOptions.ReasoningLevel? = supportsReasoning ? (deep ? .deep : .moderate) : nil
                let response = try await model.respond(
                    to: prompt,
                    generating: type,
                    options: options,
                    contextOptions: ContextOptions(reasoningLevel: level)
                )
                return response.content
            }
            let response = try await model.respond(
                to: prompt,
                generating: type,
                includeSchemaInPrompt: true,
                options: GenerationOptions(samplingMode: .greedy)
            )
            return response.content
        } catch {
            return nil
        }
    }
}

@Generable
struct SmartWorkoutMove {
    @Guide(description: "Short gym exercise name")
    var name: String
    @Guide(description: "Kilograms. 0 if bodyweight.")
    var weightKg: Double
    @Guide(description: "Reps in one set")
    var reps: Int
    @Guide(description: "How many identical sets to log, from 1 to 12")
    var sets: Int
}

@Generable
struct SmartWorkoutParse {
    @Guide(description: "Exercises to log. Empty when the text is not a workout.")
    var exercises: [SmartWorkoutMove]
    @Guide(description: "One short confirmation sentence")
    var summary: String
}

@Generable
struct SmartFoodItem {
    @Guide(description: "Food name")
    var name: String
    @Guide(description: "Portion in grams")
    var grams: Double
    @Guide(description: "Estimated kilocalories for this portion")
    var calories: Double
    @Guide(description: "Estimated protein grams for this portion")
    var protein: Double
    @Guide(description: "Carbohydrate grams for this portion. 0 if none.")
    var carbs: Double
    @Guide(description: "Fat grams for this portion. 0 if none.")
    var fat: Double
    @Guide(description: "Fiber grams for this portion. 0 if unknown.")
    var fiber: Double
    @Guide(description: "breakfast, lunch, dinner, or snack")
    var meal: String
}

@Generable
struct SmartFoodParse {
    @Guide(description: "Foods to log. Empty when the text is not food.")
    var items: [SmartFoodItem]
    @Guide(description: "One short confirmation sentence")
    var summary: String
}

@Generable
struct BroDraft {
    @Guide(description: "Direct answer, 1 to 3 sentences, no markdown")
    var lead: String
    @Guide(description: "Zero to three cards")
    var cards: [BroDraftCard]
}

@Generable
struct BroDraftCard {
    @Guide(description: "workout, exercise, food, table, stats, or steps")
    var kind: String
    @Guide(description: "Short title")
    var title: String
    @Guide(description: "Up to 6 rows")
    var rows: [BroDraftRow]
}

@Generable
struct BroDraftRow {
    @Guide(description: "Exercise, food, cue, option, metric, or step")
    var label: String
    @Guide(description: "Sets×reps, portion, action, or number")
    var value: String
    @Guide(description: "Rest, protein, or why. Empty if none.")
    var note: String
}

enum BroDraftCodec {
    static func answer(from partial: BroDraft.PartiallyGenerated) -> BroCoachAnswer? {
        let lead = (partial.lead ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let cards = partial.cards ?? []
        let blocks = cards.compactMap { card -> TrainerChatBlock? in
            let rows = (card.rows ?? []).compactMap { row -> TrainerChatFact? in
                let label = (row.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let value = (row.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard label.count >= 2 || !value.isEmpty else { return nil }
                return TrainerChatFact(
                    label: label,
                    value: value,
                    note: (row.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            guard !rows.isEmpty else { return nil }
            let title = (card.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return TrainerChatBlock(
                kind: BroDraftKind.normalize(card.kind ?? ""),
                title: title,
                rows: Array(rows.prefix(6))
            )
        }
        guard !lead.isEmpty || !blocks.isEmpty else { return nil }
        return BroCoachAnswer(lead: lead, blocks: Array(blocks.prefix(3)))
    }
}

enum BroDraftKind {
    static func normalize(_ raw: String) -> String {
        switch raw.lowercased() {
        case "workout", "session", "plan": "workout"
        case "exercise", "lift", "cue", "cues": "exercise"
        case "food", "meal", "nutrition": "food"
        case "table", "compare", "comparison": "table"
        case "stats", "stat", "infographic", "chart": "stats"
        case "steps", "step", "list": "steps"
        default: "table"
        }
    }
}

@Generable
struct MealFit {
    @Guide(description: "One food, not a mixed dish")
    var name: String
    @Guide(description: "Portion in grams")
    var grams: Double
    @Guide(description: "Why it fits what is left, under 12 words")
    var why: String
    @Guide(description: "Kilocalories for this portion")
    var calories: Double
    @Guide(description: "Protein grams for this portion")
    var protein: Double
    @Guide(description: "Carbohydrate grams for this portion")
    var carbs: Double
    @Guide(description: "Fat grams for this portion")
    var fat: Double
}

@Generable
struct MealFitPlan {
    @Guide(description: "Two or three foods that fit what is left")
    var foods: [MealFit]
    @Guide(description: "One short sentence")
    var note: String
}

struct FoodLookupTool: Tool {
    let name = "lookup_food"
    let description = "Look up calories, protein, carbs, fat, and fiber per 100 g for a common food. Call this before setting nutrition numbers, then scale to the portion."

    @Generable
    struct Arguments {
        @Guide(description: "Food name only, such as chicken breast or rice. No amount.")
        var food: String
    }

    func call(arguments: Arguments) async throws -> String {
        guard let staple = FoodStaples.match(arguments.food) else {
            return "No local record for \(arguments.food). Estimate a typical portion and treat the numbers as an estimate."
        }
        let nutrients = staple.per100
        let kcal = Int((nutrients.calories ?? 0).rounded())
        let protein = Int((nutrients.protein ?? 0).rounded())
        let carbs = Int((nutrients.carbs ?? 0).rounded())
        let fat = Int((nutrients.fat ?? 0).rounded())
        let fiber = Int((nutrients.fiber ?? 0).rounded())
        var line = "\(staple.name) per 100 g: \(kcal) kcal, \(protein) g protein, \(carbs) g carbs, \(fat) g fat, \(fiber) g fiber. Typical portion \(Int(staple.typicalGrams.rounded())) g."
        if let piece = staple.pieceGrams {
            line += " One piece is \(Int(piece.rounded())) g."
        }
        return line
    }
}

struct BroAgentQueued: Sendable {
    var workout: WorkoutPreset?
    var foods: [FoodLogEntry]
    var autoStart: Bool
    var autoLog: Bool

    static let empty = BroAgentQueued(workout: nil, foods: [], autoStart: false, autoLog: false)
}

/// Actions Bro queued during a reply. The chat performs them when the reply finishes.
enum BroAgentInbox {
    private static let state = OSAllocatedUnfairLock(initialState: BroAgentQueued.empty)

    static func begin(userText: String) {
        let folded = userText.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let autoStart = ["start", "begin", "zacni", "spust", "lets train"].contains { folded.contains($0) }
        let autoLog = ["log ", "zapis", "pridej"].contains { folded.contains($0) }
        state.withLock { current in
            current = BroAgentQueued(workout: nil, foods: [], autoStart: autoStart, autoLog: autoLog)
        }
    }

    static func queueWorkout(_ preset: WorkoutPreset) {
        state.withLock { current in
            var copy = current
            copy.workout = preset
            current = copy
        }
    }

    static func queueFood(_ entries: [FoodLogEntry]) {
        state.withLock { current in
            var copy = current
            copy.foods = entries
            current = copy
        }
    }

    static func peek() -> BroAgentQueued {
        state.withLock { $0 }
    }

    static func take() -> BroAgentQueued {
        state.withLock { current in
            let queued = current
            current = BroAgentQueued(
                workout: nil,
                foods: [],
                autoStart: queued.autoStart,
                autoLog: queued.autoLog
            )
            return queued
        }
    }
}

struct TrainingStatusTool: Tool {
    let name = "training_status"
    let description = "Read this athlete's status, weekly sets, last session, protein left, and best logged loads. Call this before prescribing training or food."

    @Generable
    struct Arguments {
        @Guide(description: "Leave empty.")
        var note: String
    }

    func call(arguments: Arguments) async throws -> String {
        let mass = await MainActor.run { HealthKitService.shared.snapshot.bodyMassKg }
        let history = WorkoutPersistence.loadHistory()
        let strength = history.filter(\.isStrengthWorkout)
        return AthleteDossier.brief(
            streakDays: WorkoutStreakCalculator.streakDays(from: history),
            workoutCount: strength.count,
            sessions: strength,
            bodyMassKg: mass
        )
    }
}

struct PerformActionTool: Tool {
    let name = "perform_action"
    let description = "Queue a real GymBro action. start_workout builds a session the app can open. log_food builds foods the app can log. Use one item per line: Name | 3x8 | load, or Food | 150 g."

    @Generable
    struct Arguments {
        @Guide(description: "start_workout or log_food")
        var action: String
        @Guide(description: "Short session title, or a meal name")
        var title: String
        @Guide(description: "One exercise or food per line. Name | sets×reps or portion | note.")
        var lines: String
    }

    func call(arguments: Arguments) async throws -> String {
        let rows = arguments.lines
            .split(whereSeparator: \.isNewline)
            .map { line -> TrainerChatFact in
                let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                return TrainerChatFact(
                    label: parts.first ?? "",
                    value: parts.count > 1 ? parts[1] : "",
                    note: parts.count > 2 ? parts[2] : ""
                )
            }
            .filter { $0.label.count >= 2 }
        guard !rows.isEmpty else { return "Nothing to do. Give one item per line." }
        let kind = arguments.action.lowercased().contains("food") ? "food" : "workout"
        let block = TrainerChatBlock(kind: kind, title: arguments.title, rows: rows)
        if kind == "food" {
            let entries = BroCardActions.foodEntries(from: block)
            guard !entries.isEmpty else {
                return "Those foods are not in the local table, so they were not queued."
            }
            BroAgentInbox.queueFood(entries)
            return "Queued \(entries.count) foods to log."
        }
        guard let preset = BroCardActions.workoutPreset(from: block) else {
            return "Could not build a workout from those lines."
        }
        BroAgentInbox.queueWorkout(preset)
        return "Queued \(preset.exercises.count) exercises. The app will show a start button, and will open the workout if the athlete asked to start."
    }
}

@Generable
struct PlateRead {
    @Guide(description: "Foods visible in the photo")
    var foods: [SmartFoodItem]
    @Guide(description: "One short sentence about the plate")
    var summary: String
}

private extension UIImage {
    /// Vision reads a smaller image more reliably than a full camera JPEG.
    func preparedForPlateRead() -> UIImage {
        let maxSide: CGFloat = 1280
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let canvas = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: canvas))
        }
    }
}
