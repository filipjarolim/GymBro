package com.filipjarolim.gymbro.ui.onboarding

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

private data class OnboardingPage(val title: String, val body: String)

private val pages = listOf(
    OnboardingPage(
        "Train on this phone",
        "Workouts, food, and supplements stay on device. Share with a coach when you sign in.",
    ),
    OnboardingPage(
        "Log sets as you lift",
        "Start a session from Home, add exercises, and log weight and reps with rest timers.",
    ),
    OnboardingPage(
        "Food and Bro",
        "Track meals in Food. Ask Bro for coaching grounded in what you actually log.",
    ),
)

@Composable
fun OnboardingScreen(onFinished: () -> Unit) {
    var index by remember { mutableIntStateOf(0) }
    val page = pages[index]
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Column {
            Spacer(modifier = Modifier.height(48.dp))
            Text(page.title, style = MaterialTheme.typography.headlineMedium)
            Spacer(modifier = Modifier.height(12.dp))
            Text(page.body, style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Button(
            onClick = {
                if (index >= pages.lastIndex) onFinished() else index++
            },
            modifier = Modifier.fillMaxWidth(),
        ) {
            Text(if (index >= pages.lastIndex) "Continue" else "Next")
        }
    }
}
