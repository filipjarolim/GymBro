package com.filipjarolim.gymbro.ui.workout

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.data.WorkoutSession
import java.time.Duration
import java.time.Instant

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SessionDetailScreen(
    session: WorkoutSession,
    onClose: () -> Unit,
) {
    val mins = runCatching {
        Duration.between(
            Instant.parse(session.startedAt),
            Instant.parse(session.endedAt ?: session.startedAt),
        ).toMinutes()
    }.getOrDefault(0)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(session.name) },
                navigationIcon = { TextButton(onClick = onClose) { Text("Close") } },
            )
        },
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                Text(
                    "${session.exercises.size} exercises · ${session.exercises.sumOf { it.sets.size }} sets · ${mins}m",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            items(session.exercises, key = { it.id }) { exercise ->
                Column {
                    Text(exercise.name, style = MaterialTheme.typography.titleMedium)
                    exercise.sets.forEachIndexed { index, set ->
                        Text(
                            "Set ${index + 1}: ${set.reps} reps" +
                                (set.weightKg?.let { " · ${it} kg" } ?: ""),
                            style = MaterialTheme.typography.bodySmall,
                        )
                    }
                }
            }
        }
    }
}
