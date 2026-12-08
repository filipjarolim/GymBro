package com.filipjarolim.gymbro.ui.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.data.WorkoutSession
import com.filipjarolim.gymbro.data.WorkoutStore
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

@Composable
fun JournalScreen(
    workouts: WorkoutStore,
    onOpenSession: (WorkoutSession) -> Unit,
) {
    val state by workouts.state.collectAsState()
    val heat = remember(state.history) { heatDays(state.history) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(20.dp),
    ) {
        Text("Journal", style = MaterialTheme.typography.headlineLarge)
        Text(
            "${state.streakDays}-day streak · ${state.history.size} sessions",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(bottom = 12.dp),
        )

        Text("Last 28 days", style = MaterialTheme.typography.titleSmall)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            heat.forEach { level ->
                Box(
                    modifier = Modifier
                        .size(10.dp)
                        .clip(RoundedCornerShape(2.dp))
                        .background(heatColor(level)),
                )
            }
        }

        if (state.history.isEmpty()) {
            Text(
                "Finished workouts show up here. Start one from Home.",
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        } else {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                items(state.history, key = { it.id }) { session ->
                    val mins = runCatching {
                        Duration.between(
                            Instant.parse(session.startedAt),
                            Instant.parse(session.endedAt ?: session.startedAt),
                        ).toMinutes()
                    }.getOrDefault(0)
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { onOpenSession(session) }
                            .padding(vertical = 8.dp),
                    ) {
                        Text(session.name, style = MaterialTheme.typography.titleMedium)
                        Text(
                            "${session.exercises.size} exercises · ${session.exercises.sumOf { it.sets.size }} sets · ${mins}m",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }
    }
}

private fun heatDays(history: List<WorkoutSession>): List<Int> {
    val counts = mutableMapOf<LocalDate, Int>()
    history.forEach { session ->
        val day = runCatching {
            Instant.parse(session.endedAt ?: session.startedAt)
                .atZone(ZoneId.systemDefault())
                .toLocalDate()
        }.getOrNull() ?: return@forEach
        counts[day] = (counts[day] ?: 0) + 1
    }
    val today = LocalDate.now()
    return (27 downTo 0).map { offset ->
        val day = today.minusDays(offset.toLong())
        (counts[day] ?: 0).coerceAtMost(3)
    }
}

private fun heatColor(level: Int): Color = when (level) {
    0 -> Color(0xFFE8EDE9)
    1 -> Color(0xFF95D5B2)
    2 -> Color(0xFF52B788)
    else -> Color(0xFF1B4332)
}
