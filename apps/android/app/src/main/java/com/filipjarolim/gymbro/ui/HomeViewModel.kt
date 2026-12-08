package com.filipjarolim.gymbro.ui

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.filipjarolim.gymbro.contracts.GymBroManifest
import com.filipjarolim.gymbro.network.CompatibilitySnapshot
import com.filipjarolim.gymbro.network.GymBroApi
import com.filipjarolim.gymbro.network.RemoteConfigSnapshot
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class HomeUiState(
    val loading: Boolean = true,
    val error: String? = null,
    val config: RemoteConfigSnapshot? = null,
    val compatibility: CompatibilitySnapshot? = null,
)

class HomeViewModel(
    private val api: GymBroApi = GymBroApi(),
) : ViewModel() {
    private val _state = MutableStateFlow(HomeUiState())
    val state: StateFlow<HomeUiState> = _state.asStateFlow()

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            _state.value = HomeUiState(loading = true)
            try {
                val compatibility = api.fetchCompatibility()
                val config = api.fetchConfig()
                val minAndroidApi = compatibility.minAndroid.toIntOrNull()
                    ?: GymBroManifest.minAndroid.toIntOrNull()
                    ?: 26
                val belowMin = android.os.Build.VERSION.SDK_INT < minAndroidApi
                _state.value = HomeUiState(
                    loading = false,
                    config = config,
                    compatibility = compatibility,
                    error = when {
                        compatibility.forceUpgrade -> "Please update GymBro to continue."
                        belowMin -> "This Android version is below the minimum API $minAndroidApi."
                        else -> null
                    },
                )
            } catch (error: Exception) {
                _state.value = HomeUiState(
                    loading = false,
                    error = error.message ?: "Could not reach GymBro API",
                )
            }
        }
    }
}
