package com.filipjarolim.gymbro.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.filipjarolim.gymbro.contracts.GymBroManifest

@Composable
fun HomeScreen(viewModel: HomeViewModel = viewModel()) {
    val state by viewModel.state.collectAsState()

    Surface(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .windowInsetsPadding(WindowInsets.safeDrawing)
                .verticalScroll(rememberScrollState())
                .padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            horizontalAlignment = Alignment.Start,
        ) {
            Text(
                text = GymBroManifest.productName,
                style = MaterialTheme.typography.displaySmall,
            )
            Text(
                text = "Android shell · shared contracts + API",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )

            when {
                state.loading -> {
                    CircularProgressIndicator(modifier = Modifier.align(Alignment.CenterHorizontally))
                }
                state.error != null && state.config == null -> {
                    Text(text = state.error!!, color = MaterialTheme.colorScheme.error)
                    Button(onClick = viewModel::refresh) { Text("Retry") }
                }
                else -> {
                    state.error?.let {
                        Text(text = it, color = MaterialTheme.colorScheme.error)
                    }
                    state.config?.let { config ->
                        Text(text = config.tagline.ifBlank { "Live remote config" })
                        Text("Auth: ${config.authStatus}")
                        Text("Sync: ${config.syncStatus}")
                        Text("Paywall enforcement: ${config.monetizationEnforcement}")
                    }
                    state.compatibility?.let { compatibility ->
                        Text("API min ${compatibility.minAPIVersion}")
                        Text("min iOS ${compatibility.minIOS} · min Android API ${compatibility.minAndroid}")
                        Text("Supported: ${compatibility.supportedAPIVersions.joinToString()}")
                    }
                    Text(
                        text = GymBroManifest.defaultAPIBaseURL,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Button(onClick = viewModel::refresh) { Text("Refresh") }
                }
            }
        }
    }
}
