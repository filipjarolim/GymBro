package com.filipjarolim.gymbro.contracts

import androidx.compose.ui.graphics.Color

/**
 * GENERATED from packages/contracts/design-tokens.json — run `./scripts/sync-contracts.sh`.
 * Do not hand-edit. iOS-canonical values; Compose interprets them via Material 3.
 */
object GymBroTokens {
    object ColorToken {
        val forest = Color(0xFF1B4332)
        val forestSoft = Color(0xFF2D6A4F)
        val mist = Color(0xFFF7F9F7)
        val manAccent = Color(0xFF4172FB)
        val womanAccent = Color(0xFFE3336B)
        val surfaceLight = Color(0xFFFFFFFF)
        val backgroundDark = Color(0xFF0F1512)
        val surfaceDark = Color(0xFF162019)
        val forestWashTop = Color(0xFFB8D1B2)
        val forestWashMid = Color(0xFFD9E0D1)
    }

    object Spacing {
        const val xxs = 4
        const val xs = 6
        const val sm = 8
        const val md = 12
        const val lg = 16
        const val xl = 20
        const val xxl = 24
        const val xxxl = 32
    }

    object Radius {
        const val chip = 10
        const val control = 12
        const val card = 16
        const val panel = 20
        const val sheet = 28
        const val homeCard = 24
    }

    object Screen {
        const val horizontal = 20
        const val section = 16
        const val bottomScrollClearance = 120
        const val cardPadding = 16
        const val homeCardPadding = 18
        const val tapTarget = 44
    }
}
