package com.filipjarolim.gymbro.ui.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.contracts.GymBroManifest
import com.filipjarolim.gymbro.data.AthletePulse
import com.filipjarolim.gymbro.data.FoodDiaryStore
import com.filipjarolim.gymbro.data.WorkoutStore
import com.filipjarolim.gymbro.design.GymBroSpacing
import com.filipjarolim.gymbro.design.gymBroScreenPadding
import java.time.Duration
import java.time.Instant

@Composable
fun HomeScreen(
    workouts: WorkoutStore,
    food: FoodDiaryStore,
    onStartWorkout: () -> Unit,
    onResumeWorkout: () -> Unit,
) {
    val workoutState by workouts.state.collectAsState()
    val foodState by food.state.collectAsState()
    val todayTotals = food.totalsFor()
    val last = workoutState.history.firstOrNull()
    val pulse = AthletePulse.compute(
        history = workoutState.history,
        todayFoodKcal = todayTotals.resolvedCalories,
        calorieGoal = foodState.calorieGoal,
    )

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .gymBroScreenPadding()
            .padding(vertical = GymBroSpacing.Screen.section),
        verticalArrangement = Arrangement.spacedBy(GymBroSpacing.lg),
    ) {
        Text(GymBroManifest.productName, style = MaterialTheme.typography.headlineLarge)
        Text(
            "Train today. Log food. Keep Bro in the loop.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        Card(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Pulse · ${pulse.label}", style = MaterialTheme.typography.titleMedium)
                Text("${pulse.score}")
                Text(
                    pulse.recoveryHint,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

        Card(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Streak", style = MaterialTheme.typography.titleMedium)
                Text("${workoutState.streakDays} day${if (workoutState.streakDays == 1) "" else "s"}")
                Text(
                    last?.let { "Last: ${it.name}" } ?: "No finished sessions yet",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

        Card(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Today’s food", style = MaterialTheme.typography.titleMedium)
                Text("${(todayTotals.resolvedCalories ?: 0.0).toInt()} kcal")
                foodState.calorieGoal?.let {
                    Text("Goal $it kcal", style = MaterialTheme.typography.bodySmall)
                }
                Text(
                    "P ${(todayTotals.protein ?: 0.0).toInt()} · C ${(todayTotals.carbs ?: 0.0).toInt()} · F ${(todayTotals.fat ?: 0.0).toInt()}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

        if (workoutState.activeSession != null) {
            Button(onClick = onResumeWorkout, modifier = Modifier.fillMaxWidth()) {
                Text("Resume ${workoutState.activeSession!!.name}")
            }
        } else {
            Button(onClick = onStartWorkout, modifier = Modifier.fillMaxWidth()) {
                Text("Start workout")
            }
        }

        OutlinedButton(
            onClick = { workouts.beginWorkout("Quick workout") },
            modifier = Modifier.fillMaxWidth(),
        ) { Text("Quick workout") }

        Text("Recent", style = MaterialTheme.typography.titleMedium)
        workoutState.history.take(5).forEach { session ->
            val duration = runCatching {
                val start = Instant.parse(session.startedAt)
                val end = Instant.parse(session.endedAt ?: session.startedAt)
                Duration.between(start, end).toMinutes()
            }.getOrDefault(0)
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Column {
                    Text(session.name)
                    Text(
                        "${session.totalSets} sets · ${duration}m",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
            Spacer(modifier = Modifier.height(8.dp))
        }
    }
}

private val com.filipjarolim.gymbro.data.WorkoutSession.totalSets: Int
    get() = exercises.sumOf { it.sets.size }
