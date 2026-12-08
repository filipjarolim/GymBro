package com.filipjarolim.gymbro.design

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.filipjarolim.gymbro.contracts.GymBroTokens
import com.filipjarolim.gymbro.data.AthleteSex

/** Colors from `GymBroTokens` — same hex as iOS (`design-tokens.json`). */
object GymBroPalette {
    val forest = GymBroTokens.ColorToken.forest
    val forestSoft = GymBroTokens.ColorToken.forestSoft
    val mist = GymBroTokens.ColorToken.mist
    val manSecondary = GymBroTokens.ColorToken.manAccent
    val womanSecondary = GymBroTokens.ColorToken.womanAccent

    fun secondary(sex: AthleteSex?): androidx.compose.ui.graphics.Color = when (sex) {
        AthleteSex.Woman -> womanSecondary
        AthleteSex.Man, null -> manSecondary
    }
}

object GymBroSpacing {
    val xxs = GymBroTokens.Spacing.xxs.dp
    val xs = GymBroTokens.Spacing.xs.dp
    val sm = GymBroTokens.Spacing.sm.dp
    val md = GymBroTokens.Spacing.md.dp
    val lg = GymBroTokens.Spacing.lg.dp
    val xl = GymBroTokens.Spacing.xl.dp
    val xxl = GymBroTokens.Spacing.xxl.dp
    val xxxl = GymBroTokens.Spacing.xxxl.dp

    object Radius {
        val chip = GymBroTokens.Radius.chip.dp
        val control = GymBroTokens.Radius.control.dp
        val card = GymBroTokens.Radius.card.dp
        val panel = GymBroTokens.Radius.panel.dp
        val sheet = GymBroTokens.Radius.sheet.dp
        val homeCard = GymBroTokens.Radius.homeCard.dp
    }

    object Screen {
        val horizontal = GymBroTokens.Screen.horizontal.dp
        val section = GymBroTokens.Screen.section.dp
        val cardPadding = GymBroTokens.Screen.cardPadding.dp
        val homeCardPadding = GymBroTokens.Screen.homeCardPadding.dp
        val tapTarget = GymBroTokens.Screen.tapTarget.dp
    }
}

fun Modifier.gymBroScreenPadding(): Modifier =
    padding(horizontal = GymBroSpacing.Screen.horizontal)

fun Modifier.gymBroCardPadding(): Modifier =
    padding(GymBroSpacing.Screen.cardPadding)

val LocalAthleteSex = staticCompositionLocalOf<AthleteSex?> { null }

@Composable
fun GymBroTheme(
    sex: AthleteSex? = null,
    content: @Composable () -> Unit,
) {
    val secondary = GymBroPalette.secondary(sex)
    val dark = isSystemInDarkTheme()
    val colors = if (dark) {
        darkColorScheme(
            primary = GymBroPalette.forestSoft,
            secondary = secondary,
            background = GymBroTokens.ColorToken.backgroundDark,
            surface = GymBroTokens.ColorToken.surfaceDark,
        )
    } else {
        lightColorScheme(
            primary = GymBroPalette.forest,
            secondary = secondary,
            background = GymBroPalette.mist,
            surface = GymBroTokens.ColorToken.surfaceLight,
        )
    }
    CompositionLocalProvider(LocalAthleteSex provides sex) {
        MaterialTheme(colorScheme = colors, content = content)
    }
}
