package com.filipjarolim.gymbro.ui.root

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Restaurant
import androidx.compose.material.icons.filled.Pets
import androidx.compose.ui.graphics.vector.ImageVector

enum class GymBroTab(
    val label: String,
    val icon: ImageVector,
) {
    Home("Home", Icons.Filled.Home),
    Journal("Journal", Icons.Filled.Book),
    Food("Food", Icons.Filled.Restaurant),
    You("You", Icons.Filled.Person),
    Bro("Bro", Icons.Filled.Pets),
}
