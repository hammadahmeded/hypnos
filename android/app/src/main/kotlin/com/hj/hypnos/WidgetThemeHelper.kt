package com.hj.hypnos

import android.content.Context
import android.graphics.Color

data class WidgetPalette(
    val backgroundRes: Int,
    val accentColor: Int,
    val secondaryColor: Int,
    val accentPillRes: Int,
    val secondaryPillRes: Int,
    val glassPillRes: Int
)

object WidgetThemeHelper {
    fun resolve(context: Context): WidgetPalette {
        val bgRes = when (NightModeStorage.getThemeMode(context)) {
            "lumyTwilight" -> R.drawable.widget_bg_twilight
            "amoledBlack" -> R.drawable.widget_bg_amoled
            else -> R.drawable.widget_bg
        }

        val (accentColor, accentPillRes) = when (NightModeStorage.getAccentTheme(context)) {
            "cyberCyan" -> Pair(Color.parseColor("#4CA7F8"), R.drawable.widget_pill_cyan)
            "emeraldMint" -> Pair(Color.parseColor("#2EE59D"), R.drawable.widget_pill_emerald)
            "violetPulse" -> Pair(Color.parseColor("#A78BFA"), R.drawable.widget_pill_violet)
            "crimsonNight" -> Pair(Color.parseColor("#FF7A59"), R.drawable.widget_pill_sunset)
            else -> Pair(Color.parseColor("#D4F440"), R.drawable.widget_pill_lime)
        }

        return WidgetPalette(
            backgroundRes = bgRes,
            accentColor = accentColor,
            secondaryColor = Color.parseColor("#4CA7F8"),
            accentPillRes = accentPillRes,
            secondaryPillRes = R.drawable.widget_pill_cyan,
            glassPillRes = R.drawable.widget_pill_glass
        )
    }
}
