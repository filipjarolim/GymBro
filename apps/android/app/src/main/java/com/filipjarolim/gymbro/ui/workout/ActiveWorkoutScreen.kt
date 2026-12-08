package com.filipjarolim.gymbro.ui.workout

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.LocalContext
import com.filipjarolim.gymbro.data.WorkoutStore
import com.filipjarolim.gymbro.notifications.GymBroNotifications
import kotlinx.coroutines.delay
import java.time.Duration
import java.time.Instant

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ActiveWorkoutScreen(
    workouts: WorkoutStore,
    onAddExercise: () -> Unit,
    onClose: () -> Unit,
) {
    val state by workouts.state.collectAsState()
    val session = state.activeSession
    val meta = state.meta
    var restLeft by remember { mutableStateOf(0L) }
    val context = LocalContext.current

    LaunchedEffect(meta.restEndsAt) {
        while (true) {
            val ends = meta.restEndsAt
            if (ends == null) {
                restLeft = 0
                delay(500)
                continue
            }
            val left = Duration.between(Instant.now(), Instant.parse(ends)).seconds
            restLeft = left.coerceAtLeast(0)
            if (left <= 0) {
                GymBroNotifications.notifyRestComplete(context)
                workouts.skipRest()
                break
            }
            delay(250)
        }
    }

    if (session == null) {
        LaunchedEffect(Unit) { onClose() }
        return
    }

    val current = session.exercises.firstOrNull { it.id == meta.currentExerciseID }
        ?: session.exercises.lastOrNull()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(session.name) },
                navigationIcon = {
                    TextButton(onClick = {
                        workouts.dismissActiveWorkoutUi()
                        onClose()
                    }) { Text("Hide") }
                },
                actions = {
                    TextButton(onClick = {
                        workouts.finishWorkout()
                        onClose()
                    }) { Text("Finish") }
                },
            )
        },
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (restLeft > 0) {
                Text("Rest ${restLeft}s", style = MaterialTheme.typography.titleLarge)
                OutlinedButton(onClick = { workouts.skipRest() }) { Text("Skip rest") }
            }

            if (current == null) {
                Text("Add an exercise to start logging sets.")
                Button(onClick = onAddExercise, modifier = Modifier.fillMaxWidth()) {
                    Text("Add exercise")
                }
            } else {
                Text(current.name, style = MaterialTheme.typography.headlineSmall)
                Text("${current.sets.size} sets logged")
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = meta.draftReps.toString(),
                        onValueChange = { text ->
                            text.toIntOrNull()?.let { workouts.updateDraft(reps = it) }
                        },
                        label = { Text("Reps") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedTextField(
                        value = meta.draftWeightKg?.toString().orEmpty(),
                        onValueChange = { text ->
                            workouts.setDraftWeight(text.toDoubleOrNull())
                        },
                        label = { Text("kg") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        modifier = Modifier.weight(1f),
                    )
                }
                Button(
                    onClick = {
                        workouts.logSet(
                            exerciseID = current.id,
                            reps = meta.draftReps,
                            weightKg = meta.draftWeightKg,
                            limb = meta.draftLimb,
                        )
                    },
                    modifier = Modifier.fillMaxWidth(),
                ) { Text("Log set") }
                OutlinedButton(onClick = onAddExercise, modifier = Modifier.fillMaxWidth()) {
                    Text("Add exercise")
                }
            }

            Text("Exercises", style = MaterialTheme.typography.titleMedium)
            LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                items(session.exercises, key = { it.id }) { exercise ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 4.dp),
                    ) {
                        TextButton(onClick = { workouts.setCurrentExercise(exercise.id) }) {
                            Text(exercise.name)
                        }
                        exercise.sets.takeLast(3).forEach { set ->
                            Text(
                                "${set.reps} × ${set.weightKg?.let { "$it kg" } ?: "BW"}",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(8.dp))
            OutlinedButton(
                onClick = {
                    workouts.discardActiveWorkout()
                    onClose()
                },
                modifier = Modifier.fillMaxWidth(),
            ) { Text("Discard workout") }
        }
    }
}
