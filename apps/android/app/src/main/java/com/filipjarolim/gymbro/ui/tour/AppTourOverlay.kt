package com.filipjarolim.gymbro.ui.tour

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

private data class TourStep(val title: String, val body: String)

private val steps = listOf(
    TourStep("Home", "Start and resume workouts. Your streak and recent sessions live here."),
    TourStep("Journal", "Every finished session lands in Journal so you can review volume over time."),
    TourStep("Food & Bro", "Log meals in Food. Ask Bro for coaching grounded in what you logged."),
)

@Composable
fun AppTourOverlay(onFinished: () -> Unit) {
    var index by remember { mutableIntStateOf(0) }
    val step = steps[index]
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.72f)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(24.dp)
                .background(MaterialTheme.colorScheme.surface, MaterialTheme.shapes.large)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text("Quick tour", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
            Text(step.title, style = MaterialTheme.typography.headlineSmall)
            Text(step.body, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Button(
                onClick = {
                    if (index >= steps.lastIndex) onFinished() else index++
                },
                modifier = Modifier.fillMaxWidth(),
            ) {
                Text(if (index >= steps.lastIndex) "Got it" else "Next")
            }
        }
    }
}
