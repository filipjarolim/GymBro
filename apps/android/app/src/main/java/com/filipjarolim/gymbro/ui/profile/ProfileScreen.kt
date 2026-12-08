package com.filipjarolim.gymbro.ui.profile

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.data.AccountSession
import com.filipjarolim.gymbro.data.UserPreferences

@Composable
fun ProfileScreen(
    prefs: UserPreferences,
    session: AccountSession,
    onOpenExercises: () -> Unit,
    onOpenPeople: () -> Unit,
    onOpenPaywall: () -> Unit,
    onSignOut: () -> Unit,
) {
    val account by session.state.collectAsState()
    var health by remember { mutableStateOf(prefs.healthConnectEnabled) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("You", style = MaterialTheme.typography.headlineLarge)
        Text(
            when {
                !account.token.isNullOrBlank() -> "Cloud session active"
                account.continueOnDevice -> "Training on this device"
                else -> "Not signed in"
            },
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        prefs.athleteSex?.let {
            Text("Sex preference: ${it.title}", style = MaterialTheme.typography.bodyMedium)
        }

        OutlinedButton(onClick = onOpenExercises, modifier = Modifier.fillMaxWidth()) {
            Text("Exercise library")
        }
        OutlinedButton(onClick = onOpenPeople, modifier = Modifier.fillMaxWidth()) {
            Text("People & chats")
        }
        OutlinedButton(onClick = onOpenPaywall, modifier = Modifier.fillMaxWidth()) {
            Text("GymBro Pro")
        }

        Column(modifier = Modifier.fillMaxWidth()) {
            Text("Health Connect", style = MaterialTheme.typography.titleMedium)
            Text(
                "Android stand-in for HealthKit sync",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Switch(
                checked = health,
                onCheckedChange = {
                    health = it
                    prefs.healthConnectEnabled = it
                },
            )
        }

        Button(onClick = onSignOut, modifier = Modifier.fillMaxWidth()) {
            Text("Sign out")
        }
    }
}
