package com.filipjarolim.gymbro.network

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.TimeUnit

class WgerApi(
    private val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(20, TimeUnit.SECONDS)
        .build(),
) {
    suspend fun search(query: String): List<Pair<Int?, String>> = withContext(Dispatchers.IO) {
        val trimmed = query.trim()
        if (trimmed.length < 2) return@withContext emptyList()
        val url =
            "https://wger.de/api/v2/exercise/search/?language=2&term=${java.net.URLEncoder.encode(trimmed, "UTF-8")}"
        val request = Request.Builder()
            .url(url)
            .header("Accept", "application/json")
            .header("User-Agent", "GymBro/1.0 (Android)")
            .get()
            .build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) throw IllegalStateException("wger HTTP ${response.code}")
            val body = response.body?.string().orEmpty()
            val root = JSONObject(body)
            val suggestions = root.optJSONArray("suggestions") ?: return@withContext emptyList()
            buildList {
                for (i in 0 until suggestions.length()) {
                    val item = suggestions.getJSONObject(i)
                    val data = item.optJSONObject("data")
                    val id = data?.optInt("id")?.takeIf { data.has("id") }
                    val name = item.optString("value").ifBlank {
                        data?.optString("name").orEmpty()
                    }
                    if (name.isNotBlank()) add(id to name)
                }
            }
        }
    }
}
