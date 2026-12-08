package com.filipjarolim.gymbro.ui.auth

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.auth.PendingGoogleSignIn
import com.filipjarolim.gymbro.auth.Pkce
import com.filipjarolim.gymbro.contracts.GymBroManifest
import com.filipjarolim.gymbro.network.GymBroApi
import kotlinx.coroutines.launch

@Composable
fun LoginScreen(
    api: GymBroApi,
    onContinueOnDevice: () -> Unit,
    externalError: String? = null,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val pending = remember { PendingGoogleSignIn(context) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val shownError = error ?: externalError

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Spacer(modifier = Modifier.height(40.dp))
        Text(GymBroManifest.productName, style = MaterialTheme.typography.displaySmall)
        Spacer(modifier = Modifier.height(8.dp))
        Text(
            "Sign in with Google to train with a coach, share workouts, and chat. Workouts still stay on this phone until you share them.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        Spacer(modifier = Modifier.height(28.dp))
        Button(
            onClick = {
                scope.launch {
                    busy = true
                    error = null
                    runCatching {
                        val verifier = Pkce.randomVerifier()
                        val challenge = Pkce.challenge(verifier)
                        pending.codeVerifier = verifier
                        val authorizationURL = api.googleStart(challenge)
                        context.startActivity(
                            Intent(Intent.ACTION_VIEW, Uri.parse(authorizationURL)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            },
                        )
                    }.onFailure {
                        pending.clear()
                        error = humanAuthError(it.message)
                    }
                    busy = false
                }
            },
            enabled = !busy,
            modifier = Modifier.fillMaxWidth(),
        ) {
            if (busy) CircularProgressIndicator(modifier = Modifier.height(20.dp))
            else Text("Continue with Google")
        }
        Spacer(modifier = Modifier.height(12.dp))
        OutlinedButton(
            onClick = onContinueOnDevice,
            enabled = !busy,
            modifier = Modifier.fillMaxWidth(),
        ) { Text("Continue on this device") }
        shownError?.let {
            Spacer(modifier = Modifier.height(16.dp))
            Text(it, color = MaterialTheme.colorScheme.error, textAlign = TextAlign.Center)
        }
    }
}

fun humanAuthError(raw: String?): String = when (raw) {
    "not_configured" -> "Google sign-in isn’t ready on the server yet."
    "access_denied" -> "Google sign-in was cancelled."
    "invalid_state", "google_exchange_failed" -> "Sign-in expired. Try Continue with Google again."
    else -> raw?.takeIf { it.isNotBlank() } ?: "Couldn’t start Google sign-in."
}

/** Completes PKCE after `gymbro://auth?code=&state=` (or error=). */
suspend fun finishGoogleAuthIfNeeded(
    uri: Uri,
    api: GymBroApi,
    pending: PendingGoogleSignIn,
): Result<String> {
    if (!uri.host.equals("auth", ignoreCase = true)) {
        return Result.failure(IllegalStateException("not_auth"))
    }
    val error = uri.getQueryParameter("error")
    if (!error.isNullOrBlank()) {
        pending.clear()
        return Result.failure(IllegalStateException(error))
    }
    val code = uri.getQueryParameter("code")
    val state = uri.getQueryParameter("state")
    val verifier = pending.codeVerifier
    if (code.isNullOrBlank() || state.isNullOrBlank() || verifier.isNullOrBlank()) {
        pending.clear()
        return Result.failure(IllegalStateException("invalid_state"))
    }
    return runCatching {
        val credential = api.googleFinish(code, verifier, state)
        pending.clear()
        credential.token
    }.onFailure { pending.clear() }
}
