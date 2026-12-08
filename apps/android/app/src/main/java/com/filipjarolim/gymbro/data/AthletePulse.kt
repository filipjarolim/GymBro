package com.filipjarolim.gymbro.data

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Port of iOS AthletePulse scoring — same inputs (sessions + food day totals).
 */
object AthletePulse {
    data class Snapshot(
        val score: Int,
        val label: String,
        val trainingLoad: Int,
        val recoveryHint: String,
    )

    fun compute(
        history: List<WorkoutSession>,
        todayFoodKcal: Double?,
        calorieGoal: Double?,
        now: LocalDate = LocalDate.now(),
    ): Snapshot {
        val recent = history.filter { daysAgo(it.endedAt ?: it.startedAt, now) <= 7 }
        val sets = recent.sumOf { session -> session.exercises.sumOf { it.sets.size } }
        val sessions = recent.size
        val trainingLoad = min(100, sessions * 18 + sets * 2)

        val nutrition = when {
            calorieGoal == null || calorieGoal <= 0 -> 55
            todayFoodKcal == null -> 40
            else -> {
                val ratio = todayFoodKcal / calorieGoal
                when {
                    ratio in 0.85..1.15 -> 90
                    ratio in 0.7..1.3 -> 70
                    else -> 45
                }
            }
        }

        val lastDay = history.firstOrNull()?.let { daysAgo(it.endedAt ?: it.startedAt, now) } ?: 14L
        val freshness = when {
            lastDay == 0L -> 85
            lastDay == 1L -> 75
            lastDay in 2L..3L -> 60
            else -> 40
        }

        val score = ((trainingLoad * 0.45) + (nutrition * 0.3) + (freshness * 0.25)).roundToInt()
            .coerceIn(0, 100)
        val label = when {
            score >= 80 -> "Locked in"
            score >= 60 -> "Solid"
            score >= 40 -> "Building"
            else -> "Quiet week"
        }
        val recoveryHint = when {
            lastDay == 0L && sets > 40 -> "Heavy day — sleep and protein matter tonight."
            lastDay >= 4L -> "Open Home and start a session when you are ready."
            else -> "Keep logging sets and meals so the pulse stays honest."
        }
        return Snapshot(score, label, trainingLoad, recoveryHint)
    }

    private fun daysAgo(iso: String, now: LocalDate): Long {
        val day = runCatching {
            Instant.parse(iso).atZone(ZoneId.systemDefault()).toLocalDate()
        }.getOrDefault(now)
        return ChronoUnit.DAYS.between(day, now)
    }
}
