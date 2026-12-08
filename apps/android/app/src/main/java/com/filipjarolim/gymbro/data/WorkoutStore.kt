package com.filipjarolim.gymbro.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.serialization.builtins.ListSerializer
import java.util.UUID
import kotlin.math.max

data class WorkoutUiState(
    val history: List<WorkoutSession> = emptyList(),
    val activeSession: WorkoutSession? = null,
    val meta: ActiveWorkoutMeta = ActiveWorkoutMeta(),
    val isShowingActiveWorkout: Boolean = false,
    val streakDays: Int = 0,
    val actionTick: Int = 0,
)

class WorkoutStore(
    private val files: JsonFileStore,
    private val prefs: UserPreferences,
) {
    private val _state = MutableStateFlow(WorkoutUiState())
    val state: StateFlow<WorkoutUiState> = _state.asStateFlow()

    init {
        reload()
    }

    fun reload() {
        val history = files.read(
            HISTORY,
            ListSerializer(WorkoutSession.serializer()),
            emptyList(),
        ).sortedByDescending { it.endedAt ?: it.startedAt }
        val activeFile = files.file(ACTIVE)
        val active = if (activeFile.exists()) {
            runCatching {
                files.json.decodeFromString(WorkoutSession.serializer(), activeFile.readText())
            }.getOrNull()?.takeIf { it.endedAt == null }
        } else {
            null
        }
        val meta = files.read(
            META,
            ActiveWorkoutMeta.serializer(),
            ActiveWorkoutMeta(defaultRestSeconds = prefs.defaultRestSeconds),
        )
        _state.value = WorkoutUiState(
            history = history,
            activeSession = active,
            meta = meta.copy(defaultRestSeconds = prefs.defaultRestSeconds),
            streakDays = streakDays(history),
            isShowingActiveWorkout = active != null && _state.value.isShowingActiveWorkout,
            actionTick = _state.value.actionTick,
        )
    }

    fun beginWorkout(named: String) {
        val current = _state.value
        if (current.activeSession != null) {
            _state.update { it.copy(isShowingActiveWorkout = true, actionTick = it.actionTick + 1) }
            return
        }
        val name = named.trim().ifEmpty { "Workout" }
        val session = WorkoutSession(name = name)
        val meta = ActiveWorkoutMeta(defaultRestSeconds = prefs.defaultRestSeconds)
        persist(session, meta, current.history)
        _state.update {
            it.copy(
                activeSession = session,
                meta = meta,
                isShowingActiveWorkout = true,
                actionTick = it.actionTick + 1,
            )
        }
    }

    fun resumeActiveWorkout() {
        if (_state.value.activeSession != null) {
            _state.update { it.copy(isShowingActiveWorkout = true, actionTick = it.actionTick + 1) }
        }
    }

    fun dismissActiveWorkoutUi() {
        _state.update { it.copy(isShowingActiveWorkout = false) }
    }

    fun finishWorkout(): WorkoutSession? {
        val session = _state.value.activeSession ?: return null
        val finished = session.copy(endedAt = IsoClock.now())
        val history = listOf(finished) + _state.value.history
        persist(null, ActiveWorkoutMeta(defaultRestSeconds = prefs.defaultRestSeconds), history)
        files.delete(ACTIVE)
        files.delete(META)
        _state.update {
            it.copy(
                activeSession = null,
                meta = ActiveWorkoutMeta(defaultRestSeconds = prefs.defaultRestSeconds),
                history = history,
                streakDays = streakDays(history),
                isShowingActiveWorkout = false,
                actionTick = it.actionTick + 1,
            )
        }
        return finished
    }

    fun discardActiveWorkout() {
        files.delete(ACTIVE)
        files.delete(META)
        _state.update {
            it.copy(
                activeSession = null,
                meta = ActiveWorkoutMeta(defaultRestSeconds = prefs.defaultRestSeconds),
                isShowingActiveWorkout = false,
                actionTick = it.actionTick + 1,
            )
        }
    }

    fun addExercise(name: String, wgerExerciseID: Int? = null) {
        if (_state.value.activeSession == null) beginWorkout("Workout")
        val trimmed = name.trim()
        if (trimmed.isEmpty()) return
        val entry = WorkoutExerciseEntry(name = trimmed, wgerExerciseID = wgerExerciseID)
        _state.update { s ->
            val session = s.activeSession ?: return@update s
            val updated = session.copy(exercises = session.exercises + entry)
            val meta = s.meta.copy(currentExerciseID = entry.id, draftReps = 10, draftWeightKg = null)
            persist(updated, meta, s.history)
            s.copy(activeSession = updated, meta = meta, actionTick = s.actionTick + 1)
        }
    }

    fun setCurrentExercise(id: String) {
        _state.update { s ->
            val meta = s.meta.copy(currentExerciseID = id)
            persist(s.activeSession, meta, s.history)
            s.copy(meta = meta, actionTick = s.actionTick + 1)
        }
    }

    fun updateDraft(reps: Int? = null, weightKg: Double? = null, limb: String? = null) {
        _state.update { s ->
            val meta = s.meta.copy(
                draftReps = reps ?: s.meta.draftReps,
                draftWeightKg = if (reps != null || weightKg != null || limb != null) {
                    weightKg ?: s.meta.draftWeightKg
                } else {
                    s.meta.draftWeightKg
                },
                draftLimb = limb ?: s.meta.draftLimb,
            )
            persist(s.activeSession, meta, s.history)
            s.copy(meta = meta)
        }
    }

    fun setDraftWeight(weightKg: Double?) {
        _state.update { s ->
            val meta = s.meta.copy(draftWeightKg = weightKg)
            persist(s.activeSession, meta, s.history)
            s.copy(meta = meta)
        }
    }

    fun logSet(
        exerciseID: String,
        reps: Int,
        weightKg: Double?,
        limb: String = LimbLoad.Bilateral.raw,
        effort: String = SetEffort.Mid.raw,
        restAfter: Boolean = true,
    ) {
        _state.update { s ->
            val session = s.activeSession ?: return@update s
            val idx = session.exercises.indexOfFirst { it.id == exerciseID }
            if (idx < 0) return@update s
            val set = WorkoutSet(
                weightKg = weightKg,
                reps = max(1, reps),
                limbLoad = limb,
                effort = effort,
            )
            val exercises = session.exercises.toMutableList()
            val exercise = exercises[idx]
            exercises[idx] = exercise.copy(sets = exercise.sets + set)
            val updated = session.copy(exercises = exercises)
            val restEnds = if (restAfter) {
                java.time.Instant.now().plusSeconds(s.meta.defaultRestSeconds.toLong()).toString()
            } else {
                null
            }
            val meta = s.meta.copy(
                currentExerciseID = exerciseID,
                draftReps = reps,
                draftWeightKg = weightKg,
                draftLimb = limb,
                restEndsAt = restEnds,
            )
            persist(updated, meta, s.history)
            s.copy(activeSession = updated, meta = meta, actionTick = s.actionTick + 1)
        }
    }

    fun skipRest() {
        _state.update { s ->
            val meta = s.meta.copy(restEndsAt = null)
            persist(s.activeSession, meta, s.history)
            s.copy(meta = meta, actionTick = s.actionTick + 1)
        }
    }

    private fun persist(active: WorkoutSession?, meta: ActiveWorkoutMeta, history: List<WorkoutSession>) {
        files.write(HISTORY, ListSerializer(WorkoutSession.serializer()), history)
        if (active != null) {
            files.write(ACTIVE, WorkoutSession.serializer(), active)
            files.write(META, ActiveWorkoutMeta.serializer(), meta)
        }
    }

    private fun streakDays(history: List<WorkoutSession>): Int {
        val days = history.mapNotNull { session ->
            runCatching {
                java.time.Instant.parse(session.endedAt ?: session.startedAt)
                    .atZone(java.time.ZoneId.systemDefault())
                    .toLocalDate()
            }.getOrNull()
        }.toSortedSet(compareByDescending { it })
        if (days.isEmpty()) return 0
        var streak = 0
        var cursor = java.time.LocalDate.now()
        for (day in days) {
            if (day == cursor || day == cursor.minusDays(1) && streak == 0 && day != java.time.LocalDate.now()) {
                // allow yesterday start
            }
            if (day == cursor) {
                streak++
                cursor = cursor.minusDays(1)
            } else if (streak == 0 && day == java.time.LocalDate.now().minusDays(1)) {
                streak = 1
                cursor = day.minusDays(1)
            } else {
                break
            }
        }
        return streak
    }

    companion object {
        private const val HISTORY = "workout-history.json"
        private const val ACTIVE = "active-workout.json"
        private const val META = "active-workout-meta.json"
    }
}
