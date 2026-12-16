package com.simohypers.limusic.ui.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Limusic's dark palette as a Material 3 scheme: tinted near-black neutrals and a crimson accent. */
internal val LimusicDarkColorScheme: ColorScheme =
    darkColorScheme(
        primary = LimusicDark.primary,
        onPrimary = LimusicDark.onPrimary,
        primaryContainer = LimusicDark.primaryContainer,
        onPrimaryContainer = LimusicDark.onPrimaryContainer,
        inversePrimary = LimusicLight.primary,
        secondary = LimusicDark.mutedForeground,
        onSecondary = LimusicDark.background,
        secondaryContainer = LimusicDark.secondary,
        onSecondaryContainer = LimusicDark.foreground,
        tertiary = LimusicDark.primary,
        onTertiary = LimusicDark.onPrimary,
        tertiaryContainer = LimusicDark.primaryContainer,
        onTertiaryContainer = LimusicDark.onPrimaryContainer,
        background = LimusicDark.background,
        onBackground = LimusicDark.foreground,
        surface = LimusicDark.background,
        onSurface = LimusicDark.foreground,
        surfaceVariant = LimusicDark.muted,
        onSurfaceVariant = LimusicDark.mutedForeground,
        surfaceTint = LimusicDark.primary,
        inverseSurface = LimusicDark.foreground,
        inverseOnSurface = LimusicDark.background,
        error = LimusicDark.destructive,
        onError = LimusicDark.background,
        outline = LimusicDark.ring,
        outlineVariant = LimusicDark.secondary,
        scrim = Color.Black,
        surfaceBright = LimusicDark.surfaceHighest,
        surfaceDim = LimusicDark.background,
        surfaceContainerLowest = LimusicDark.surfaceLowest,
        surfaceContainerLow = LimusicDark.surfaceLow,
        surfaceContainer = LimusicDark.surface,
        surfaceContainerHigh = LimusicDark.card,
        surfaceContainerHighest = LimusicDark.surfaceHighest,
    )

/**
 * The Roundness setting as a multiple of the corners the app was drawn with (desktop's 0.45rem).
 * Written by [AppTheme] and read through [rounded], so every shape built in composition follows it.
 * A shape kept in a top-level val would be built once at scale 1, hence the getters on those.
 */
object Corners {
    var scale by mutableFloatStateOf(1f)
        internal set
}

/** A rounded shape drawn at [radius] for the default roundness, scaled by the setting. */
fun rounded(radius: Dp): RoundedCornerShape = RoundedCornerShape(radius * Corners.scale)

fun rounded(
    topStart: Dp = 0.dp,
    topEnd: Dp = 0.dp,
    bottomEnd: Dp = 0.dp,
    bottomStart: Dp = 0.dp,
): RoundedCornerShape {
    val k = Corners.scale
    return RoundedCornerShape(topStart * k, topEnd * k, bottomEnd * k, bottomStart * k)
}
