package com.filipjarolim.gymbro

import android.content.Context
import com.filipjarolim.gymbro.data.AccountSession
import com.filipjarolim.gymbro.data.FoodDiaryStore
import com.filipjarolim.gymbro.data.JsonFileStore
import com.filipjarolim.gymbro.data.RecipeStore
import com.filipjarolim.gymbro.data.SupplementStore
import com.filipjarolim.gymbro.data.TrainerChatStore
import com.filipjarolim.gymbro.data.UserPreferences
import com.filipjarolim.gymbro.data.WorkoutStore
import com.filipjarolim.gymbro.network.GymBroApi

class AppContainer(context: Context) {
    private val appContext = context.applicationContext
    val prefs = UserPreferences(appContext)
    val files = JsonFileStore(appContext)
    val workouts = WorkoutStore(files, prefs)
    val food = FoodDiaryStore(files, prefs)
    val recipes = RecipeStore(files)
    val supplements = SupplementStore(files)
    val trainer = TrainerChatStore(files)
    val account = AccountSession(prefs)
    val api = GymBroApi()
}
