package com.filipjarolim.gymbro.ui.food

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.data.FoodDiaryStore
import com.filipjarolim.gymbro.data.FoodLogEntry
import com.filipjarolim.gymbro.data.MealSlot
import com.filipjarolim.gymbro.data.RecipeStore
import com.filipjarolim.gymbro.data.SupplementStore
import com.filipjarolim.gymbro.network.CatalogFood
import com.filipjarolim.gymbro.network.OpenFoodFactsClient
import kotlinx.coroutines.launch

@Composable
fun FoodScreen(
    food: FoodDiaryStore,
    @Suppress("UNUSED_PARAMETER") recipes: RecipeStore,
    @Suppress("UNUSED_PARAMETER") supplements: SupplementStore,
    onOpenRecipes: () -> Unit,
    onOpenSupplements: () -> Unit,
) {
    val foodState by food.state.collectAsState()
    val today = food.entriesFor()
    val totals = food.totalsFor()
    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<CatalogFood>>(emptyList()) }
    var error by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val client = remember { OpenFoodFactsClient() }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(20.dp),
    ) {
        Text("Food", style = MaterialTheme.typography.headlineLarge)
        Text(
            "${(totals.resolvedCalories ?: 0.0).toInt()} kcal today" +
                (foodState.calorieGoal?.let { " / ${it.toInt()}" } ?: ""),
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 8.dp)) {
            OutlinedButton(onClick = onOpenRecipes) { Text("Recipes") }
            OutlinedButton(onClick = onOpenSupplements) { Text("Supplements") }
        }

        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            label = { Text("Search foods") },
            modifier = Modifier.fillMaxWidth(),
        )
        Button(
            onClick = {
                scope.launch {
                    error = null
                    runCatching { client.search(query) }
                        .onSuccess { results = it }
                        .onFailure { error = it.message }
                }
            },
            enabled = query.trim().length >= 2,
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 8.dp),
        ) { Text("Search Open Food Facts") }
        error?.let { Text(it, color = MaterialTheme.colorScheme.error) }

        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            items(results) { product ->
                TextButton(
                    onClick = {
                        food.log(
                            FoodLogEntry(
                                name = product.name,
                                brand = product.brand,
                                meal = MealSlot.suggested().raw,
                                per100g = product.per100g,
                                source = "openFoodFacts",
                                code = product.code,
                            ),
                        )
                    },
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column {
                        Text(product.name)
                        Text(
                            listOfNotNull(product.brand, product.per100g.resolvedCalories?.let { "${it.toInt()} kcal/100g" })
                                .joinToString(" · "),
                            style = MaterialTheme.typography.bodySmall,
                        )
                    }
                }
            }
            item { Text("Today", style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(top = 12.dp)) }
            items(today, key = { it.id }) { entry ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(entry.name)
                        Text(
                            "${entry.meal} · ${(entry.calories ?: 0.0).toInt()} kcal · ${entry.grams.toInt()} g",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    TextButton(onClick = { food.delete(entry.id) }) { Text("Delete") }
                }
            }
        }
    }
}
