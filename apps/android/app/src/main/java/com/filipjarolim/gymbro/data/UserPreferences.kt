package com.filipjarolim.gymbro.data

import android.content.Context

/** Mirrors iOS GymBroUserPreferences keys. */
class UserPreferences(context: Context) {
    private val prefs = context.getSharedPreferences("gymbro.prefs", Context.MODE_PRIVATE)

    var athleteSex: AthleteSex?
        get() = AthleteSex.fromRaw(prefs.getString(KEY_SEX, null))
        set(value) {
            prefs.edit().apply {
                if (value == null) remove(KEY_SEX) else putString(KEY_SEX, value.raw)
            }.apply()
        }

    var onboardingCompleted: Boolean
        get() = prefs.getBoolean(KEY_ONBOARDING, false)
        set(value) = prefs.edit().putBoolean(KEY_ONBOARDING, value).apply()

    var tourCompleted: Boolean
        get() = prefs.getBoolean(KEY_TOUR, false)
        set(value) = prefs.edit().putBoolean(KEY_TOUR, value).apply()

    var defaultRestSeconds: Int
        get() {
            val stored = prefs.getInt(KEY_REST, 0)
            return if (stored == 0) 90 else stored.coerceIn(30, 300)
        }
        set(value) = prefs.edit().putInt(KEY_REST, value.coerceIn(30, 300)).apply()

    var continueOnDevice: Boolean
        get() = prefs.getBoolean(KEY_DEVICE, false)
        set(value) = prefs.edit().putBoolean(KEY_DEVICE, value).apply()

    var sessionToken: String?
        get() = prefs.getString(KEY_TOKEN, null)
        set(value) {
            prefs.edit().apply {
                if (value.isNullOrBlank()) remove(KEY_TOKEN) else putString(KEY_TOKEN, value)
            }.apply()
        }

    var calorieGoal: Double?
        get() {
            val v = prefs.getFloat(KEY_CAL_GOAL, -1f)
            return if (v > 0) v.toDouble() else null
        }
        set(value) {
            prefs.edit().apply {
                if (value == null || value <= 0) remove(KEY_CAL_GOAL)
                else putFloat(KEY_CAL_GOAL, value.toFloat())
            }.apply()
        }

    /** Android stand-in for HealthKit opt-in. */
    var healthConnectEnabled: Boolean
        get() = prefs.getBoolean(KEY_HEALTH, false)
        set(value) = prefs.edit().putBoolean(KEY_HEALTH, value).apply()

    companion object {
        private const val KEY_SEX = "gymbro.athleteSex"
        private const val KEY_ONBOARDING = "gymbro.onboarding.completed"
        private const val KEY_TOUR = "gymbro.tour.completed"
        private const val KEY_REST = "gymbro.defaultRestSeconds"
        private const val KEY_DEVICE = "gymbro.continueOnDevice"
        private const val KEY_TOKEN = "gymbro.sessionToken"
        private const val KEY_CAL_GOAL = "gymbro.food.calorieGoal"
        private const val KEY_HEALTH = "gymbro.healthConnect.enabled"
    }
}
