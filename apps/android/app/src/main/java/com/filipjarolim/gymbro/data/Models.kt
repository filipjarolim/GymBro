package com.filipjarolim.gymbro.data

import kotlinx.serialization.Serializable
import java.util.UUID

enum class AthleteSex(val raw: String) {
    Man("man"),
    Woman("woman");

    val title: String
        get() = when (this) {
            Man -> "Man"
            Woman -> "Woman"
        }

    companion object {
        fun fromRaw(raw: String?): AthleteSex? = entries.firstOrNull { it.raw == raw }
    }
}

enum class SetEffort(val raw: String) {
    Warmup("warmup"),
    Mid("mid"),
    Failure("failure");

    val title: String
        get() = when (this) {
            Warmup -> "Warm-up"
            Mid -> "Working"
            Failure -> "Failure"
        }
}

enum class LimbLoad(val raw: String) {
    Bilateral("bilateral"),
    Left("left"),
    Right("right");
}

enum class ActivityKind(val raw: String) {
    Strength("strength"),
    Cardio("cardio");
}

enum class MealSlot(val raw: String) {
    Breakfast("breakfast"),
    Lunch("lunch"),
    Dinner("dinner"),
    Snack("snack");

    val title: String
        get() = raw.replaceFirstChar { it.uppercase() }

    companion object {
        fun suggested(hour: Int = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)): MealSlot =
            when (hour) {
                in 5..10 -> Breakfast
                in 11..15 -> Lunch
                in 16..20 -> Dinner
                else -> Snack
            }
    }
}

@Serializable
data class WorkoutSet(
    val id: String = UUID.randomUUID().toString(),
    val weightKg: Double? = null,
    val reps: Int,
    val limbLoad: String = LimbLoad.Bilateral.raw,
    val effort: String = SetEffort.Mid.raw,
    val completedAt: String = IsoClock.now(),
)

@Serializable
data class WorkoutExerciseEntry(
    val id: String = UUID.randomUUID().toString(),
    val wgerExerciseID: Int? = null,
    val name: String,
    val muscleGroupRawValues: List<String> = emptyList(),
    val sets: List<WorkoutSet> = emptyList(),
    val note: String? = null,
    val plannedReps: Int? = null,
    val plannedWeightKg: Double? = null,
    val plannedLimb: String? = null,
)

@Serializable
data class WorkoutSession(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val startedAt: String = IsoClock.now(),
    val endedAt: String? = null,
    val exercises: List<WorkoutExerciseEntry> = emptyList(),
    val activityKind: String = ActivityKind.Strength.raw,
    val distanceMeters: Double? = null,
)

@Serializable
data class ActiveWorkoutMeta(
    val currentExerciseID: String? = null,
    val draftReps: Int = 10,
    val draftWeightKg: Double? = null,
    val draftLimb: String = LimbLoad.Bilateral.raw,
    val defaultRestSeconds: Int = 90,
    val restEndsAt: String? = null,
)

@Serializable
data class FoodNutrients(
    val calories: Double? = null,
    val protein: Double? = null,
    val carbs: Double? = null,
    val fat: Double? = null,
    val saturatedFat: Double? = null,
    val sugars: Double? = null,
    val fiber: Double? = null,
    val salt: Double? = null,
) {
    val resolvedCalories: Double?
        get() {
            if (calories != null && calories > 0) return calories
            val estimate = (protein ?: 0.0) * 4 + (carbs ?: 0.0) * 4 + (fat ?: 0.0) * 9
            return if (estimate > 0) estimate else calories
        }

    fun scaledToGrams(grams: Double): FoodNutrients {
        val f = grams / 100.0
        fun s(v: Double?) = v?.times(f)
        return FoodNutrients(s(calories), s(protein), s(carbs), s(fat), s(saturatedFat), s(sugars), s(fiber), s(salt))
    }
}

@Serializable
data class FoodLogEntry(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val brand: String? = null,
    val meal: String = MealSlot.Snack.raw,
    val loggedAt: String = IsoClock.now(),
    val grams: Double = 100.0,
    val per100g: FoodNutrients = FoodNutrients(),
    val source: String? = null,
    val code: String? = null,
) {
    val nutrients: FoodNutrients get() = per100g.scaledToGrams(grams)
    val calories: Double? get() = nutrients.resolvedCalories
}

@Serializable
data class Recipe(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val summary: String? = null,
    val servings: Int = 1,
    val prepMinutes: Int = 0,
    val cookMinutes: Int = 0,
    val restMinutes: Int = 0,
    val notes: String? = null,
    val ingredients: List<RecipeIngredient> = emptyList(),
    val steps: List<RecipeStep> = emptyList(),
)

@Serializable
data class RecipeIngredient(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val grams: Double,
    val per100g: FoodNutrients = FoodNutrients(),
    val quantityLabel: String? = null,
    val note: String? = null,
)

@Serializable
data class RecipeStep(
    val id: String = UUID.randomUUID().toString(),
    val text: String,
    val minutes: Int = 0,
    val seconds: Int = 0,
    val temperatureC: Int? = null,
)

@Serializable
data class Supplement(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val doseLabel: String? = null,
    val notes: String? = null,
    val remindHour: Int? = null,
    val remindMinute: Int? = null,
)

@Serializable
data class SupplementLogEntry(
    val id: String = UUID.randomUUID().toString(),
    val supplementID: String,
    val takenAt: String = IsoClock.now(),
)

@Serializable
data class ChatMessage(
    val id: String = UUID.randomUUID().toString(),
    val role: String,
    val text: String,
    val createdAt: String = IsoClock.now(),
)

object IsoClock {
    fun now(): String = java.time.Instant.now().toString()

    fun parseMillis(iso: String): Long = runCatching {
        java.time.Instant.parse(iso).toEpochMilli()
    }.getOrDefault(System.currentTimeMillis())
}
