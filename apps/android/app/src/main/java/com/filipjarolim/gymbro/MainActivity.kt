package com.filipjarolim.gymbro

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.filipjarolim.gymbro.ui.root.GymBroApp
import com.filipjarolim.gymbro.workout.ActiveWorkoutService

class MainActivity : ComponentActivity() {
    private lateinit var container: AppContainer
    private var deepLink by mutableStateOf<Uri?>(null)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        container = (application as GymBroApplication).container
        enableEdgeToEdge()
        deepLink = intent?.data ?: intentDeepLink(intent)
        setContent {
            GymBroApp(
                container = container,
                deepLink = deepLink,
                onDeepLinkConsumed = { deepLink = null },
            )
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        deepLink = intent.data ?: intentDeepLink(intent)
        if (intent.action == ActiveWorkoutService.ACTION_RESUME_WORKOUT) {
            container.workouts.resumeActiveWorkout()
        }
    }

    private fun intentDeepLink(intent: Intent?): Uri? {
        if (intent?.action == ActiveWorkoutService.ACTION_RESUME_WORKOUT) {
            return Uri.parse("gymbro://workout")
        }
        return null
    }
}
