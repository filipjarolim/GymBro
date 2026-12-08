import Foundation

/// Keyword replies when no model is available or the model returns nothing.
enum TrainerCoachAgent {
    static func fallback(to userMessage: String, workoutCount: Int, streakDays: Int) -> String {
        let text = userMessage.lowercased()

        if text.contains("hello") || text.contains("hi") || text.contains("ahoj") || text.contains("čau") {
            if OpenModelReady.value {
                return L10n.text("Hey — I’m here. Ask for a workout, a lift, or what to eat.")
            }
            return L10n.text("Hey — I’m Bro. The on-device model isn’t available right now, so I’m using local tips. Ask about streak, workouts, food, or rest.")
        }
        if text.contains("streak") || text.contains("série") || text.contains("serie") {
            return streakDays > 0
                ? L10n.text("You’re on a \(streakDays)-day streak. Protect it with a short session today even if it’s light.")
                : L10n.text("No streak yet — log any workout today and we’ll start building momentum.")
        }
        if let form = formLead(for: text) {
            return form
        }
        if wantsWorkout(text) {
            if workoutCount == 0 {
                return L10n.text("Start with a full-body template from Home. Keep the first sets easy — leave 2 reps in reserve.")
            }
            return L10n.text("You’ve logged \(workoutCount) workouts here. Repeat what worked last time and add one small progression (weight, reps, or an extra set).")
        }
        if wantsFood(text) {
            return L10n.text("Use the Food tab for your real diary. Aim for steady protein across meals — consistency beats perfection.")
        }
        if text.contains("rest") || text.contains("sleep") || text.contains("odpočinek") || text.contains("odpocinek") {
            return L10n.text("Recovery is training. If you’re beat, cut volume by about 30% instead of skipping entirely.")
        }
        if wantsStats(text) {
            return L10n.text("Open Journal and tap the sparkles button for a week review once the model is available.")
        }

        if OpenModelReady.value {
            return L10n.text("I missed that. Ask me again in one sentence.")
        }
        return L10n.text("Got it. The model isn’t ready on this iPhone, so I can only use local workout counts. What are you training next?")
    }

    /// Same honest lead as `fallback`, plus a card the athlete can start or log.
    static func localAnswer(
        to userMessage: String,
        workoutCount: Int,
        streakDays: Int,
        recentLifts: [String] = []
    ) -> BroCoachAnswer {
        let text = userMessage.lowercased()
        let lead = fallback(to: userMessage, workoutCount: workoutCount, streakDays: streakDays)
        var blocks: [TrainerChatBlock] = []
        if let form = formBlock(for: text) {
            blocks.append(form)
        } else if wantsWorkout(text) {
            blocks.append(workoutBlock(workoutCount: workoutCount, recentLifts: recentLifts))
        }
        if wantsFood(text), blocks.count < 2, let food = foodBlock() {
            blocks.append(food)
        }
        if wantsStats(text), blocks.count < 2 {
            blocks.append(statsBlock(workoutCount: workoutCount, streakDays: streakDays))
        }
        return BroCoachAnswer(lead: lead, blocks: blocks)
    }

    private static func wantsWorkout(_ text: String) -> Bool {
        ["workout", "train", "trénink", "trenink", "session", "split"].contains { text.contains($0) }
    }

    private static func wantsFood(_ text: String) -> Bool {
        ["protein", "food", "jídlo", "jidlo", "eat", "meal", "kalori", "calorie"].contains { text.contains($0) }
    }

    private static func wantsStats(_ text: String) -> Bool {
        ["streak", "série", "serie", "week", "statistik", "review", "progress", "týden", "tyden", "how am i", "jak jsem"].contains { text.contains($0) }
    }

    private static func formLead(for text: String) -> String? {
        if text.contains("bench") || text.contains("benč") || text.contains("benc") {
            return L10n.text("Bench press: pin the shoulder blades, touch the lower chest, and drive your feet into the floor.")
        }
        if text.contains("squat") || text.contains("dřep") || text.contains("drep") {
            return L10n.text("Squat: brace before you descend, sit between your hips, and stop at least at parallel.")
        }
        if text.contains("deadlift") || text.contains("mrtv") {
            return L10n.text("Deadlift: bar over mid-foot, lats tight, and stand up with the bar staying on your legs.")
        }
        if text.contains("overhead") || text.contains("military") || text.contains("shoulder press") {
            return L10n.text("Overhead press: ribs down, bar close to the face, and lock out over the middle of the foot.")
        }
        if text.contains("pull-up") || text.contains("pullup") || text.contains("shyby") || text.contains("shyb") {
            return L10n.text("Pull-up: hang with straight arms, pull the elbows to the ribs, and clear the chin without swinging.")
        }
        if containsRow(text) {
            return L10n.text("Row: chest proud, pull the elbows past the ribs, and don’t shrug the weight up.")
        }
        return nil
    }

    private static func containsRow(_ text: String) -> Bool {
        text.contains(" row") || text.hasPrefix("row") || text.contains("přítah") || text.contains("pritah") || text.contains("bent-over")
    }

    private static func formBlock(for text: String) -> TrainerChatBlock? {
        let rows: [(String, String, String)]
        let title: String
        if text.contains("bench") || text.contains("benč") || text.contains("benc") {
            title = L10n.text("Bench press")
            rows = [
                ("Setup", L10n.text("Shoulder blades down and together"), L10n.text("Stable base")),
                ("Bar path", L10n.text("Lower chest, slight arc"), L10n.text("Don’t press from the shoulders")),
                ("Legs", L10n.text("Feet flat, drive the floor"), L10n.text("Keeps the torso tight")),
                ("Range", L10n.text("Touch the chest, then lock out"), L10n.text("Don’t bounce")),
            ]
        } else if text.contains("squat") || text.contains("dřep") || text.contains("drep") {
            title = L10n.text("Squat")
            rows = [
                ("Stance", L10n.text("About shoulder width"), L10n.text("Toes slightly out")),
                ("Brace", L10n.text("Breath in, ribs down"), L10n.text("Hold it for the whole rep")),
                ("Depth", L10n.text("Thighs at least parallel"), L10n.text("Knees track over the toes")),
                ("Stand", L10n.text("Drive the floor away"), L10n.text("Don’t let the chest collapse")),
            ]
        } else if text.contains("deadlift") || text.contains("mrtv") {
            title = L10n.text("Deadlift")
            rows = [
                ("Setup", L10n.text("Bar over mid-foot"), L10n.text("Shins close to the bar")),
                ("Hinge", L10n.text("Hips back, flat back"), L10n.text("Lats tight before you pull")),
                ("Pull", L10n.text("Push the floor away"), L10n.text("Bar stays on the legs")),
                ("Lockout", L10n.text("Hips and chest finish together"), L10n.text("Don’t lean back")),
            ]
        } else if text.contains("overhead") || text.contains("military") || text.contains("shoulder press") {
            title = L10n.text("Overhead press")
            rows = [
                ("Brace", L10n.text("Glutes and abs on"), L10n.text("Ribs stay down")),
                ("Path", L10n.text("Bar close to the face"), L10n.text("Head moves through at the top")),
                ("Lockout", L10n.text("Bar over mid-foot"), L10n.text("Biceps by the ears")),
            ]
        } else if text.contains("pull-up") || text.contains("pullup") || text.contains("shyby") || text.contains("shyb") {
            title = L10n.text("Pull-up")
            rows = [
                ("Hang", L10n.text("Straight arms, shoulders set"), L10n.text("Don’t start from a shrug")),
                ("Pull", L10n.text("Elbows to the ribs"), L10n.text("Chin clears the bar")),
                ("Lower", L10n.text("Control it down"), L10n.text("No swing")),
            ]
        } else if containsRow(text) {
            title = L10n.text("Row")
            rows = [
                ("Setup", L10n.text("Chest proud, hips back"), L10n.text("Neutral neck")),
                ("Pull", L10n.text("Elbows past the ribs"), L10n.text("Squeeze the back, don’t shrug")),
                ("Lower", L10n.text("Reach without rounding"), L10n.text("Full range")),
            ]
        } else {
            return nil
        }
        return TrainerChatBlock(
            kind: "exercise",
            title: title,
            rows: rows.map { TrainerChatFact(label: $0.0, value: $0.1, note: $0.2) }
        )
    }

    private static func workoutBlock(workoutCount: Int, recentLifts: [String]) -> TrainerChatBlock {
        var seen = Set<String>()
        var names: [String] = []
        for raw in recentLifts {
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = name.lowercased()
            guard name.count >= 2, seen.insert(key).inserted else { continue }
            names.append(name)
            if names.count == 5 { break }
        }
        if names.isEmpty {
            let starter = [
                ("Back Squat", "3×8"),
                ("Bench Press", "3×8"),
                ("Barbell Row", "3×8"),
                ("Romanian Deadlift", "3×8"),
            ]
            return TrainerChatBlock(
                kind: "workout",
                title: workoutCount == 0 ? L10n.text("First session") : L10n.text("Full body"),
                rows: starter.map {
                    TrainerChatFact(label: $0.0, value: $0.1, note: L10n.text("Leave 2 reps in reserve"))
                }
            )
        }
        return TrainerChatBlock(
            kind: "workout",
            title: L10n.text("Next session"),
            rows: names.map {
                TrainerChatFact(label: $0, value: "3×8", note: L10n.text("Match last time, then add a little"))
            }
        )
    }

    private static func foodBlock() -> TrainerChatBlock? {
        let foods = FoodStaples.ideas(remainingCalories: 600, remainingProtein: 40, avoiding: "", meal: "snack")
        let rows = foods.prefix(3).map { food in
            TrainerChatFact(label: food.name, value: "\(Int(food.grams.rounded())) g", note: food.why)
        }
        guard !rows.isEmpty else { return nil }
        return TrainerChatBlock(kind: "food", title: L10n.text("Next meal"), rows: Array(rows))
    }

    private static func statsBlock(workoutCount: Int, streakDays: Int) -> TrainerChatBlock {
        TrainerChatBlock(
            kind: "stats",
            title: L10n.text("On this iPhone"),
            rows: [
                TrainerChatFact(label: L10n.text("Streak"), value: "\(streakDays) d", note: ""),
                TrainerChatFact(label: L10n.text("Workouts"), value: "\(workoutCount)", note: ""),
            ]
        )
    }
}
