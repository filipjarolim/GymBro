package com.filipjarolim.gymbro.auth

import android.content.Context

/** Holds the PKCE verifier while the system browser completes Google OAuth. */
class PendingGoogleSignIn(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences("gymbro.oauth", Context.MODE_PRIVATE)

    var codeVerifier: String?
        get() = prefs.getString(KEY_VERIFIER, null)
        set(value) {
            prefs.edit().apply {
                if (value.isNullOrBlank()) remove(KEY_VERIFIER) else putString(KEY_VERIFIER, value)
            }.apply()
        }

    fun clear() {
        prefs.edit().remove(KEY_VERIFIER).apply()
    }

    companion object {
        private const val KEY_VERIFIER = "google.codeVerifier"
    }
}
