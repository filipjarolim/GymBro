package com.filipjarolim.gymbro.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.serialization.builtins.ListSerializer
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

data class FoodUiState(
    val entries: List<FoodLogEntry> = emptyList(),
    val calorieGoal: Double? = null,
)

class FoodDiaryStore(
    private val files: JsonFileStore,
    private val prefs: UserPreferences,
) {
    private val _state = MutableStateFlow(FoodUiState())
    val state: StateFlow<FoodUiState> = _state.asStateFlow()

    init {
        reload()
    }

    fun reload() {
        val entries = files.read(LOG, ListSerializer(FoodLogEntry.serializer()), emptyList())
            .sortedByDescending { it.loggedAt }
        _state.value = FoodUiState(entries = entries, calorieGoal = prefs.calorieGoal)
    }

    fun setCalorieGoal(goal: Double?) {
        prefs.calorieGoal = goal
        _state.update { it.copy(calorieGoal = goal) }
    }

    fun log(entry: FoodLogEntry) {
        _state.update { s ->
            val next = listOf(entry) + s.entries
            files.write(LOG, ListSerializer(FoodLogEntry.serializer()), next)
            s.copy(entries = next)
        }
    }

    fun delete(id: String) {
        _state.update { s ->
            val next = s.entries.filterNot { it.id == id }
            files.write(LOG, ListSerializer(FoodLogEntry.serializer()), next)
            s.copy(entries = next)
        }
    }

    fun entriesFor(day: LocalDate = LocalDate.now()): List<FoodLogEntry> =
        _state.value.entries.filter { entryDay(it) == day }

    fun totalsFor(day: LocalDate = LocalDate.now()): FoodNutrients {
        val list = entriesFor(day)
        fun sum(sel: (FoodNutrients) -> Double?): Double =
            list.sumOf { sel(it.nutrients) ?: 0.0 }
        return FoodNutrients(
            calories = sum { it.resolvedCalories },
            protein = sum { it.protein },
            carbs = sum { it.carbs },
            fat = sum { it.fat },
        )
    }

    private fun entryDay(entry: FoodLogEntry): LocalDate =
        runCatching {
            Instant.parse(entry.loggedAt).atZone(ZoneId.systemDefault()).toLocalDate()
        }.getOrDefault(LocalDate.now())

    companion object {
        private const val LOG = "food-log.json"
    }
}
