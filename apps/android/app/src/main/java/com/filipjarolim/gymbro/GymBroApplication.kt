package com.filipjarolim.gymbro

import android.app.Application
import com.filipjarolim.gymbro.notifications.GymBroNotifications

class GymBroApplication : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
        GymBroNotifications.ensureChannels(this)
    }
}
