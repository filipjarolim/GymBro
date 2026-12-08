package com.filipjarolim.gymbro.ui.workout

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.data.WorkoutStore
import com.filipjarolim.gymbro.network.WgerApi
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ExercisePickerScreen(
    workouts: WorkoutStore,
    onDone: () -> Unit,
) {
    var query by remember { mutableStateOf("") }
    var custom by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<Pair<Int?, String>>>(emptyList()) }
    var error by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val api = remember { WgerApi() }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Add exercise") },
                navigationIcon = { TextButton(onClick = onDone) { Text("Close") } },
            )
        },
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(16.dp),
        ) {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                label = { Text("Search wger") },
                modifier = Modifier.fillMaxWidth(),
            )
            Button(
                onClick = {
                    scope.launch {
                        error = null
                        runCatching { api.search(query) }
                            .onSuccess { results = it }
                            .onFailure { error = it.message }
                    }
                },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 8.dp),
                enabled = query.trim().length >= 2,
            ) { Text("Search") }
            error?.let { Text(it, color = androidx.compose.material3.MaterialTheme.colorScheme.error) }

            OutlinedTextField(
                value = custom,
                onValueChange = { custom = it },
                label = { Text("Or type a name") },
                modifier = Modifier.fillMaxWidth(),
            )
            Button(
                onClick = {
                    workouts.addExercise(custom)
                    onDone()
                },
                enabled = custom.isNotBlank(),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 8.dp),
            ) { Text("Add custom") }

            LazyColumn {
                items(results) { (id, name) ->
                    TextButton(
                        onClick = {
                            workouts.addExercise(name, wgerExerciseID = id)
                            onDone()
                        },
                        modifier = Modifier.fillMaxWidth(),
                    ) { Text(name) }
                }
            }
        }
    }
}
