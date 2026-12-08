package com.filipjarolim.gymbro.network

import com.filipjarolim.gymbro.contracts.GymBroManifest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject
import java.util.concurrent.TimeUnit

data class CompatibilitySnapshot(
    val minIOS: String,
    val minAndroid: String,
    val minAPIVersion: String,
    val supportedAPIVersions: List<String>,
    val forceUpgrade: Boolean,
)

data class RemoteConfigSnapshot(
    val productName: String,
    val tagline: String,
    val authStatus: String,
    val syncStatus: String,
    val monetizationEnforcement: Boolean,
)

data class GoogleCredential(
    val token: String,
    val email: String?,
    val displayName: String?,
)

/**
 * Thin HTTP client for the shared Vercel API.
 * Uses [GymBroManifest] routes — never hard-code product paths here.
 */
class GymBroApi(
    private val baseURL: String = GymBroManifest.defaultAPIBaseURL,
    private val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(20, TimeUnit.SECONDS)
        .build(),
) {
    private val userAgent = "${GymBroManifest.productName}/1.0 (Android)"
    private val jsonMedia = "application/json; charset=utf-8".toMediaType()

    suspend fun fetchCompatibility(): CompatibilitySnapshot = withContext(Dispatchers.IO) {
        val json = getJson(GymBroManifest.APIRoute.compatibility)
        CompatibilitySnapshot(
            minIOS = json.optString("minIOS").ifBlank { GymBroManifest.minIOS },
            // Production may lag behind contracts until web is redeployed.
            minAndroid = json.optString("minAndroid").ifBlank { GymBroManifest.minAndroid },
            minAPIVersion = json.optString("minAPIVersion").ifBlank { GymBroManifest.minAPIVersion },
            supportedAPIVersions = json.optJSONArray("supportedAPIVersions")?.let { arr ->
                buildList {
                    for (i in 0 until arr.length()) add(arr.getString(i))
                }
            }?.takeIf { it.isNotEmpty() } ?: GymBroManifest.supportedAPIVersions,
            forceUpgrade = json.optBoolean("forceUpgrade", false),
        )
    }

    suspend fun fetchConfig(): RemoteConfigSnapshot = withContext(Dispatchers.IO) {
        val json = getJson(GymBroManifest.APIRoute.config)
        val product = json.optJSONObject("product") ?: JSONObject()
        val features = json.optJSONObject("features") ?: JSONObject()
        val auth = features.optJSONObject("auth") ?: JSONObject()
        val sync = features.optJSONObject("sync") ?: JSONObject()
        val monetization = features.optJSONObject("monetization") ?: JSONObject()
        RemoteConfigSnapshot(
            productName = product.optString("name", GymBroManifest.productName),
            tagline = product.optString("tagline"),
            authStatus = auth.optString("status"),
            syncStatus = sync.optString("status"),
            monetizationEnforcement = monetization.optBoolean("enforcement", false),
        )
    }

    /** Same PKCE start as iOS CloudAPI.googleStart — never open this path as a browser page. */
    suspend fun googleStart(codeChallenge: String): String = withContext(Dispatchers.IO) {
        val body = JSONObject().put("codeChallenge", codeChallenge).toString()
        val json = postJson(GymBroManifest.APIRoute.googleStart, body)
        val url = json.optString("authorizationURL")
        if (url.isBlank()) {
            val error = json.optString("error").ifBlank { "google_start_failed" }
            throw IllegalStateException(error)
        }
        url
    }

    suspend fun googleFinish(code: String, codeVerifier: String, state: String): GoogleCredential =
        withContext(Dispatchers.IO) {
            val body = JSONObject()
                .put("code", code)
                .put("codeVerifier", codeVerifier)
                .put("state", state)
                .toString()
            val json = postJson(GymBroManifest.APIRoute.googleFinish, body)
            val token = json.optString("token")
            if (token.isBlank()) {
                val error = json.optString("error").ifBlank { "google_finish_failed" }
                throw IllegalStateException(error)
            }
            val user = json.optJSONObject("user")
            GoogleCredential(
                token = token,
                email = user?.optString("email")?.ifBlank { null },
                displayName = user?.optString("name")?.ifBlank { null }
                    ?: user?.optString("displayName")?.ifBlank { null },
        )
    }

    private fun getJson(path: String): JSONObject {
        val url = baseURL.trimEnd('/') + path
        val request = Request.Builder()
            .url(url)
            .header("User-Agent", userAgent)
            .header("Accept", "application/json")
            .get()
            .build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) {
                throw IllegalStateException("HTTP ${response.code} for $path")
            }
            val body = response.body?.string().orEmpty()
            return JSONObject(body)
        }
    }

    private fun postJson(path: String, jsonBody: String): JSONObject {
        val url = baseURL.trimEnd('/') + path
        val request = Request.Builder()
            .url(url)
            .header("User-Agent", userAgent)
            .header("Accept", "application/json")
            .post(jsonBody.toRequestBody(jsonMedia))
            .build()
        client.newCall(request).execute().use { response ->
            val body = response.body?.string().orEmpty()
            val json = runCatching { JSONObject(body) }.getOrElse { JSONObject() }
            if (!response.isSuccessful) {
                val error = json.optString("error").ifBlank { "HTTP ${response.code}" }
                throw IllegalStateException(error)
            }
            return json
        }
    }
}
