package com.filipjarolim.gymbro.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.serialization.builtins.ListSerializer

class RecipeStore(private val files: JsonFileStore) {
    private val _recipes = MutableStateFlow<List<Recipe>>(emptyList())
    val recipes: StateFlow<List<Recipe>> = _recipes.asStateFlow()

    init {
        reload()
    }

    fun reload() {
        _recipes.value = files.read(FILE, ListSerializer(Recipe.serializer()), emptyList())
    }

    fun save(recipe: Recipe) {
        _recipes.update { list ->
            val next = list.filterNot { it.id == recipe.id } + recipe
            files.write(FILE, ListSerializer(Recipe.serializer()), next)
            next.sortedBy { it.name.lowercase() }
        }
    }

    fun delete(id: String) {
        _recipes.update { list ->
            val next = list.filterNot { it.id == id }
            files.write(FILE, ListSerializer(Recipe.serializer()), next)
            next
        }
    }

    fun recipe(id: String): Recipe? = _recipes.value.firstOrNull { it.id == id }

    companion object {
        private const val FILE = "recipes.json"
    }
}
