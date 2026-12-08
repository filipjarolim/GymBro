import Foundation

/// Gym staples that wger often names oddly or omits — always available in the picker.
enum ExerciseCatalogCurated {
    struct Entry: Sendable {
        let name: String
        let muscles: [MuscleGroup]
        let equipment: String?
        let category: String
    }

    static let staples: [Entry] = [
        // Chest
        .init(name: "Barbell Bench Press", muscles: [.chest, .triceps, .shoulders], equipment: "Barbell", category: "Chest"),
        .init(name: "Incline Barbell Bench Press", muscles: [.chest, .shoulders, .triceps], equipment: "Barbell", category: "Chest"),
        .init(name: "Decline Barbell Bench Press", muscles: [.chest, .triceps], equipment: "Barbell", category: "Chest"),
        .init(name: "Dumbbell Bench Press", muscles: [.chest, .triceps, .shoulders], equipment: "Dumbbell", category: "Chest"),
        .init(name: "Incline Dumbbell Press", muscles: [.chest, .shoulders, .triceps], equipment: "Dumbbell", category: "Chest"),
        .init(name: "Decline Dumbbell Press", muscles: [.chest, .triceps], equipment: "Dumbbell", category: "Chest"),
        .init(name: "Dumbbell Fly", muscles: [.chest], equipment: "Dumbbell", category: "Chest"),
        .init(name: "Incline Dumbbell Fly", muscles: [.chest], equipment: "Dumbbell", category: "Chest"),
        .init(name: "Cable Crossover", muscles: [.chest], equipment: "Cable", category: "Chest"),
        .init(name: "Pec Deck", muscles: [.chest], equipment: "Machine", category: "Chest"),
        .init(name: "Push-Up", muscles: [.chest, .triceps, .shoulders], equipment: nil, category: "Chest"),
        .init(name: "Chest Dip", muscles: [.chest, .triceps], equipment: nil, category: "Chest"),

        // Shoulders
        .init(name: "Overhead Press", muscles: [.shoulders, .triceps], equipment: "Barbell", category: "Shoulders"),
        .init(name: "Dumbbell Shoulder Press", muscles: [.shoulders, .triceps], equipment: "Dumbbell", category: "Shoulders"),
        .init(name: "Arnold Press", muscles: [.shoulders, .triceps], equipment: "Dumbbell", category: "Shoulders"),
        .init(name: "Lateral Raise", muscles: [.shoulders], equipment: "Dumbbell", category: "Shoulders"),
        .init(name: "Cable Lateral Raise", muscles: [.shoulders], equipment: "Cable", category: "Shoulders"),
        .init(name: "Front Raise", muscles: [.shoulders], equipment: "Dumbbell", category: "Shoulders"),
        .init(name: "Rear Delt Fly", muscles: [.shoulders], equipment: "Dumbbell", category: "Shoulders"),
        .init(name: "Face Pull", muscles: [.shoulders, .traps], equipment: "Cable", category: "Shoulders"),
        .init(name: "Barbell Shrug", muscles: [.traps], equipment: "Barbell", category: "Shoulders"),
        .init(name: "Dumbbell Shrug", muscles: [.traps], equipment: "Dumbbell", category: "Shoulders"),

        // Back
        .init(name: "Pull-Up", muscles: [.lats, .biceps], equipment: nil, category: "Back"),
        .init(name: "Chin-Up", muscles: [.lats, .biceps], equipment: nil, category: "Back"),
        .init(name: "Lat Pulldown", muscles: [.lats, .biceps], equipment: "Cable", category: "Back"),
        .init(name: "Barbell Row", muscles: [.lats, .traps, .biceps], equipment: "Barbell", category: "Back"),
        .init(name: "Pendlay Row", muscles: [.lats, .traps, .biceps], equipment: "Barbell", category: "Back"),
        .init(name: "Dumbbell Row", muscles: [.lats, .biceps], equipment: "Dumbbell", category: "Back"),
        .init(name: "Seated Cable Row", muscles: [.lats, .biceps], equipment: "Cable", category: "Back"),
        .init(name: "T-Bar Row", muscles: [.lats, .traps], equipment: "Barbell", category: "Back"),
        .init(name: "Straight-Arm Pulldown", muscles: [.lats], equipment: "Cable", category: "Back"),
        .init(name: "Deadlift", muscles: [.hamstrings, .glutes, .traps, .lats], equipment: "Barbell", category: "Back"),
        .init(name: "Romanian Deadlift", muscles: [.hamstrings, .glutes], equipment: "Barbell", category: "Back"),
        .init(name: "Dumbbell Romanian Deadlift", muscles: [.hamstrings, .glutes], equipment: "Dumbbell", category: "Back"),
        .init(name: "Rack Pull", muscles: [.traps, .lats, .hamstrings], equipment: "Barbell", category: "Back"),

        // Legs
        .init(name: "Back Squat", muscles: [.quads, .glutes], equipment: "Barbell", category: "Legs"),
        .init(name: "Front Squat", muscles: [.quads, .glutes], equipment: "Barbell", category: "Legs"),
        .init(name: "Goblet Squat", muscles: [.quads, .glutes], equipment: "Dumbbell", category: "Legs"),
        .init(name: "Leg Press", muscles: [.quads, .glutes], equipment: "Machine", category: "Legs"),
        .init(name: "Hack Squat", muscles: [.quads, .glutes], equipment: "Machine", category: "Legs"),
        .init(name: "Bulgarian Split Squat", muscles: [.quads, .glutes], equipment: "Dumbbell", category: "Legs"),
        .init(name: "Walking Lunge", muscles: [.quads, .glutes], equipment: "Dumbbell", category: "Legs"),
        .init(name: "Reverse Lunge", muscles: [.quads, .glutes], equipment: "Dumbbell", category: "Legs"),
        .init(name: "Leg Extension", muscles: [.quads], equipment: "Machine", category: "Legs"),
        .init(name: "Lying Leg Curl", muscles: [.hamstrings], equipment: "Machine", category: "Legs"),
        .init(name: "Seated Leg Curl", muscles: [.hamstrings], equipment: "Machine", category: "Legs"),
        .init(name: "Hip Thrust", muscles: [.glutes], equipment: "Barbell", category: "Legs"),
        .init(name: "Glute Bridge", muscles: [.glutes], equipment: nil, category: "Legs"),
        .init(name: "Standing Calf Raise", muscles: [.calves], equipment: "Machine", category: "Legs"),
        .init(name: "Seated Calf Raise", muscles: [.calves], equipment: "Machine", category: "Legs"),
        .init(name: "Hip Abduction", muscles: [.glutes], equipment: "Machine", category: "Legs"),
        .init(name: "Hip Adduction", muscles: [.quads], equipment: "Machine", category: "Legs"),

        // Arms
        .init(name: "Barbell Curl", muscles: [.biceps], equipment: "Barbell", category: "Arms"),
        .init(name: "Dumbbell Curl", muscles: [.biceps], equipment: "Dumbbell", category: "Arms"),
        .init(name: "Hammer Curl", muscles: [.biceps, .forearms], equipment: "Dumbbell", category: "Arms"),
        .init(name: "Preacher Curl", muscles: [.biceps], equipment: "Barbell", category: "Arms"),
        .init(name: "Cable Curl", muscles: [.biceps], equipment: "Cable", category: "Arms"),
        .init(name: "Concentration Curl", muscles: [.biceps], equipment: "Dumbbell", category: "Arms"),
        .init(name: "Triceps Pushdown", muscles: [.triceps], equipment: "Cable", category: "Arms"),
        .init(name: "Rope Pushdown", muscles: [.triceps], equipment: "Cable", category: "Arms"),
        .init(name: "Skull Crusher", muscles: [.triceps], equipment: "Barbell", category: "Arms"),
        .init(name: "Overhead Triceps Extension", muscles: [.triceps], equipment: "Dumbbell", category: "Arms"),
        .init(name: "Close-Grip Bench Press", muscles: [.triceps, .chest], equipment: "Barbell", category: "Arms"),
        .init(name: "Triceps Dip", muscles: [.triceps, .chest], equipment: nil, category: "Arms"),

        // Core
        .init(name: "Plank", muscles: [.abs], equipment: nil, category: "Abs"),
        .init(name: "Hanging Leg Raise", muscles: [.abs], equipment: nil, category: "Abs"),
        .init(name: "Cable Crunch", muscles: [.abs], equipment: "Cable", category: "Abs"),
        .init(name: "Ab Wheel Rollout", muscles: [.abs], equipment: nil, category: "Abs"),
        .init(name: "Russian Twist", muscles: [.obliques, .abs], equipment: nil, category: "Abs"),
        .init(name: "Dead Bug", muscles: [.abs], equipment: nil, category: "Abs"),

        // Carries / misc
        .init(name: "Farmer Carry", muscles: [.traps, .forearms, .abs], equipment: "Dumbbell", category: "Other"),
        .init(name: "Sled Push", muscles: [.quads, .glutes], equipment: nil, category: "Other"),
    ]

    static func asExercises() -> [WgerExerciseInfo] {
        staples.enumerated().map { index, entry in
            WgerExerciseInfo(
                localID: -(index + 1),
                name: entry.name,
                categoryName: entry.category,
                primaryMuscles: entry.muscles,
                equipmentName: entry.equipment
            )
        }
    }
}
