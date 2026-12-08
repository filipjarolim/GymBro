package com.filipjarolim.gymbro.network

import com.filipjarolim.gymbro.contracts.GymBroManifest
import com.filipjarolim.gymbro.data.FoodNutrients
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.TimeUnit

data class CatalogFood(
    val code: String,
    val name: String,
    val brand: String?,
    val per100g: FoodNutrients,
)

class OpenFoodFactsClient(
    private val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(20, TimeUnit.SECONDS)
        .build(),
) {
    private val userAgent = "${GymBroManifest.productName}/1.0 (Android)"

    suspend fun search(query: String): List<CatalogFood> = withContext(Dispatchers.IO) {
        val trimmed = query.trim()
        if (trimmed.length < 2) return@withContext emptyList()
        val url =
            "https://world.openfoodfacts.org/cgi/search.pl?search_terms=${java.net.URLEncoder.encode(trimmed, "UTF-8")}&search_simple=1&action=process&json=1&page_size=24"
        val request = Request.Builder()
            .url(url)
            .header("User-Agent", userAgent)
            .header("Accept", "application/json")
            .get()
            .build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) throw IllegalStateException("OFF HTTP ${response.code}")
            val products = JSONObject(response.body?.string().orEmpty()).optJSONArray("products")
                ?: return@withContext emptyList()
            buildList {
                for (i in 0 until products.length()) {
                    val p = products.getJSONObject(i)
                    val name = p.optString("product_name").ifBlank { p.optString("product_name_en") }
                    if (name.isBlank()) continue
                    val nutriments = p.optJSONObject("nutriments")
                    add(
                        CatalogFood(
                            code = p.optString("code").ifBlank { name },
                            name = name,
                            brand = p.optString("brands").ifBlank { null },
                            per100g = FoodNutrients(
                                calories = nutriments?.optDoubleOrNull("energy-kcal_100g"),
                                protein = nutriments?.optDoubleOrNull("proteins_100g"),
                                carbs = nutriments?.optDoubleOrNull("carbohydrates_100g"),
                                fat = nutriments?.optDoubleOrNull("fat_100g"),
                            ),
                        ),
                    )
                }
            }
        }
    }
}

private fun JSONObject.optDoubleOrNull(key: String): Double? =
    if (has(key) && !isNull(key)) optDouble(key).takeUnless { it.isNaN() } else null
