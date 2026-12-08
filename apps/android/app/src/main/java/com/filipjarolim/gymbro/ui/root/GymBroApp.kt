package com.filipjarolim.gymbro.ui.root

import android.net.Uri
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.filipjarolim.gymbro.AppContainer
import com.filipjarolim.gymbro.auth.PendingGoogleSignIn
import com.filipjarolim.gymbro.data.WorkoutSession
import com.filipjarolim.gymbro.design.GymBroTheme
import com.filipjarolim.gymbro.ui.auth.LoginScreen
import com.filipjarolim.gymbro.ui.auth.finishGoogleAuthIfNeeded
import com.filipjarolim.gymbro.ui.auth.humanAuthError
import com.filipjarolim.gymbro.ui.food.FoodScreen
import com.filipjarolim.gymbro.ui.food.RecipesScreen
import com.filipjarolim.gymbro.ui.food.SupplementsScreen
import com.filipjarolim.gymbro.ui.home.HomeScreen
import com.filipjarolim.gymbro.ui.journal.JournalScreen
import com.filipjarolim.gymbro.ui.onboarding.OnboardingScreen
import com.filipjarolim.gymbro.ui.onboarding.SexSelectionScreen
import com.filipjarolim.gymbro.ui.paywall.PaywallScreen
import com.filipjarolim.gymbro.ui.profile.ProfileScreen
import com.filipjarolim.gymbro.ui.social.PeopleScreen
import com.filipjarolim.gymbro.ui.tour.AppTourOverlay
import com.filipjarolim.gymbro.ui.trainer.TrainerScreen
import com.filipjarolim.gymbro.ui.workout.ActiveWorkoutScreen
import com.filipjarolim.gymbro.ui.workout.ExerciseLibraryScreen
import com.filipjarolim.gymbro.ui.workout.ExercisePickerScreen
import com.filipjarolim.gymbro.ui.workout.SessionDetailScreen
import com.filipjarolim.gymbro.workout.ActiveWorkoutService

private enum class Gate { Sex, Onboarding, Login, Root }

@Composable
fun GymBroApp(
    container: AppContainer,
    deepLink: Uri? = null,
    onDeepLinkConsumed: () -> Unit = {},
) {
    val prefs = container.prefs
    val account by container.account.state.collectAsState()
    var sex by remember { mutableStateOf(prefs.athleteSex) }
    var onboardingDone by remember { mutableStateOf(prefs.onboardingCompleted) }
    var tourDone by remember { mutableStateOf(prefs.tourCompleted) }
    var tab by remember { mutableStateOf(GymBroTab.Home) }
    var showRecipes by remember { mutableStateOf(false) }
    var showSupplements by remember { mutableStateOf(false) }
    var showPicker by remember { mutableStateOf(false) }
    var showLibrary by remember { mutableStateOf(false) }
    var showPeople by remember { mutableStateOf(false) }
    var showPaywall by remember { mutableStateOf(false) }
    var selectedSession by remember { mutableStateOf<WorkoutSession?>(null) }
    var gateTick by remember { mutableStateOf(0) }
    var authError by remember { mutableStateOf<String?>(null) }

    val workoutState by container.workouts.state.collectAsState()
    val context = LocalContext.current
    val pendingGoogle = remember { PendingGoogleSignIn(context) }

    val gate = when {
        sex == null -> Gate.Sex
        !onboardingDone -> Gate.Onboarding
        !account.canEnterApp -> Gate.Login
        else -> Gate.Root
    }

    LaunchedEffect(deepLink) {
        val uri = deepLink ?: return@LaunchedEffect
        if (uri.host.equals("auth", ignoreCase = true)) {
            val result = finishGoogleAuthIfNeeded(uri, container.api, pendingGoogle)
            result
                .onSuccess { token ->
                    container.account.setToken(token)
                    authError = null
                    gateTick++
                }
                .onFailure { err ->
                    if (err.message != "not_auth") {
                        authError = humanAuthError(err.message)
                    }
                }
            onDeepLinkConsumed()
            return@LaunchedEffect
        }
        if (gate != Gate.Root) return@LaunchedEffect
        if (uri.host.equals("workout", ignoreCase = true) || uri.path?.contains("workout") == true) {
            if (workoutState.activeSession == null) {
                container.workouts.beginWorkout("Workout")
            } else {
                container.workouts.resumeActiveWorkout()
            }
            onDeepLinkConsumed()
        }
    }

    LaunchedEffect(workoutState.activeSession?.id, workoutState.activeSession?.endedAt) {
        val active = workoutState.activeSession
        if (active != null && active.endedAt == null) {
            ActiveWorkoutService.start(context, active.name)
        } else {
            ActiveWorkoutService.stop(context)
        }
    }

    GymBroTheme(sex = sex) {
        when (gate) {
            Gate.Sex -> SexSelectionScreen { chosen ->
                prefs.athleteSex = chosen
                sex = chosen
                gateTick++
            }
            Gate.Onboarding -> OnboardingScreen {
                prefs.onboardingCompleted = true
                onboardingDone = true
                gateTick++
            }
            Gate.Login -> LoginScreen(
                api = container.api,
                onContinueOnDevice = {
                    container.account.continueOnDevice()
                    gateTick++
                },
                externalError = authError,
            )
            Gate.Root -> {
                Box(modifier = Modifier.fillMaxSize()) {
                    Scaffold(
                        bottomBar = {
                            NavigationBar {
                                GymBroTab.entries.forEach { item ->
                                    NavigationBarItem(
                                        selected = tab == item,
                                        onClick = { tab = item },
                                        icon = {
                                            Icon(item.icon, contentDescription = item.label)
                                        },
                                        label = { Text(item.label) },
                                    )
                                }
                            }
                        },
                    ) { padding ->
                        Box(modifier = Modifier.padding(padding)) {
                            when (tab) {
                                GymBroTab.Home -> HomeScreen(
                                    workouts = container.workouts,
                                    food = container.food,
                                    onStartWorkout = { container.workouts.beginWorkout("Workout") },
                                    onResumeWorkout = { container.workouts.resumeActiveWorkout() },
                                )
                                GymBroTab.Journal -> JournalScreen(
                                    workouts = container.workouts,
                                    onOpenSession = { selectedSession = it },
                                )
                                GymBroTab.Food -> FoodScreen(
                                    food = container.food,
                                    recipes = container.recipes,
                                    supplements = container.supplements,
                                    onOpenRecipes = { showRecipes = true },
                                    onOpenSupplements = { showSupplements = true },
                                )
                                GymBroTab.You -> ProfileScreen(
                                    prefs = prefs,
                                    session = container.account,
                                    onOpenExercises = { showLibrary = true },
                                    onOpenPeople = { showPeople = true },
                                    onOpenPaywall = { showPaywall = true },
                                    onSignOut = {
                                        container.account.signOut()
                                        gateTick++
                                    },
                                )
                                GymBroTab.Bro -> TrainerScreen(container.trainer)
                            }
                        }
                    }

                    if (workoutState.isShowingActiveWorkout && workoutState.activeSession != null) {
                        ActiveWorkoutScreen(
                            workouts = container.workouts,
                            onAddExercise = { showPicker = true },
                            onClose = { container.workouts.dismissActiveWorkoutUi() },
                        )
                    }
                    if (showPicker) {
                        ExercisePickerScreen(
                            workouts = container.workouts,
                            onDone = { showPicker = false },
                        )
                    }
                    if (showRecipes) {
                        RecipesScreen(recipes = container.recipes, onClose = { showRecipes = false })
                    }
                    if (showSupplements) {
                        SupplementsScreen(store = container.supplements, onClose = { showSupplements = false })
                    }
                    if (showLibrary) {
                        ExerciseLibraryScreen(onClose = { showLibrary = false })
                    }
                    if (showPeople) {
                        PeopleScreen(onClose = { showPeople = false })
                    }
                    if (showPaywall) {
                        PaywallScreen(onClose = { showPaywall = false })
                    }
                    selectedSession?.let { session ->
                        SessionDetailScreen(
                            session = session,
                            onClose = { selectedSession = null },
                        )
                    }
                    if (!tourDone) {
                        AppTourOverlay {
                            prefs.tourCompleted = true
                            tourDone = true
                        }
                    }
                }
            }
        }
    }
}
