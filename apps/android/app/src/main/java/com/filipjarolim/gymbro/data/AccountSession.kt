package com.filipjarolim.gymbro.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

data class AccountState(
    val token: String? = null,
    val continueOnDevice: Boolean = false,
) {
    val canEnterApp: Boolean get() = continueOnDevice || !token.isNullOrBlank()
}

class AccountSession(private val prefs: UserPreferences) {
    private val _state = MutableStateFlow(
        AccountState(token = prefs.sessionToken, continueOnDevice = prefs.continueOnDevice),
    )
    val state: StateFlow<AccountState> = _state.asStateFlow()

    fun continueOnDevice() {
        prefs.continueOnDevice = true
        _state.value = AccountState(token = prefs.sessionToken, continueOnDevice = true)
    }

    fun setToken(token: String?) {
        prefs.sessionToken = token
        _state.value = AccountState(token = token, continueOnDevice = prefs.continueOnDevice)
    }

    fun signOut() {
        prefs.sessionToken = null
        prefs.continueOnDevice = false
        _state.value = AccountState()
    }
}
