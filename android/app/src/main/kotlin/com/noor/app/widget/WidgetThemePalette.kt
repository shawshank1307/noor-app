package com.noor.app.widget

import androidx.compose.ui.graphics.Color

data class WidgetThemeColors(
    val id: String,
    val bgTopArgb: Int,
    val bgBottomArgb: Int,
    val bgTop: Color,
    val bgBottom: Color,
    val receivedBubble: Color,
    val sentBubble: Color,
    val accentGold: Color,
    val highlightRed: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val timePillBg: Color,
)

object WidgetThemePalette {
    fun forId(themeId: String?): WidgetThemeColors {
        return when (themeId) {
            "wada_diamine_naples" -> WidgetThemeColors(
                id = "wada_diamine_naples",
                bgTopArgb = 0xFFFBF5EC.toInt(),
                bgBottomArgb = 0xFFF3EADB.toInt(),
                bgTop = Color(0xFFFBF5EC),
                bgBottom = Color(0xFFF3EADB),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFF1E5B45),
                accentGold = Color(0xFFC9972B),
                highlightRed = Color(0xFF1E5B45),
                textPrimary = Color(0xFF1E2622),
                textSecondary = Color(0xFF4D5E55),
                timePillBg = Color(0xBD1E2622),
            )
            "wada_vandyke_turquoise" -> WidgetThemeColors(
                id = "wada_vandyke_turquoise",
                bgTopArgb = 0xFFF4FAF7.toInt(),
                bgBottomArgb = 0xFFE7F2EC.toInt(),
                bgTop = Color(0xFFF4FAF7),
                bgBottom = Color(0xFFE7F2EC),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFF962939),
                accentGold = Color(0xFFC9972B),
                highlightRed = Color(0xFF962939),
                textPrimary = Color(0xFF23181A),
                textSecondary = Color(0xFF5A4B4E),
                timePillBg = Color(0xB823181A),
            )
            "wada_candlelight_night" -> WidgetThemeColors(
                id = "wada_candlelight_night",
                bgTopArgb = 0xFF130D0F.toInt(),
                bgBottomArgb = 0xFF0C0709.toInt(),
                bgTop = Color(0xFF130D0F),
                bgBottom = Color(0xFF0C0709),
                receivedBubble = Color(0xFF241A1D),
                sentBubble = Color(0xFFC23A55),
                accentGold = Color(0xFFE4BB62),
                highlightRed = Color(0xFFC23A55),
                textPrimary = Color(0xFFF8EDE8),
                textSecondary = Color(0xFFBBA8A6),
                timePillBg = Color(0xD6130D0F),
            )
            else -> WidgetThemeColors(
                id = "wada_pompeian_ivory",
                bgTopArgb = 0xFFFBF5EC.toInt(),
                bgBottomArgb = 0xFFF3EADB.toInt(),
                bgTop = Color(0xFFFBF5EC),
                bgBottom = Color(0xFFF3EADB),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFFA3182F),
                accentGold = Color(0xFFC9972B),
                highlightRed = Color(0xFFA3182F),
                textPrimary = Color(0xFF2B1A1F),
                textSecondary = Color(0xFF6A5558),
                timePillBg = Color(0xB82B1A1F),
            )
        }
    }

    fun formatTimeAgo(timestampMs: Long, nowMs: Long = System.currentTimeMillis()): String {
        if (timestampMs <= 0L) return ""
        val diffSeconds = (nowMs - timestampMs) / 1000L
        if (diffSeconds < 45L) return "Just now"
        val mins = diffSeconds / 60L
        if (mins < 60L) return "${mins}m ago"
        val hours = mins / 60L
        if (hours < 24L) return "${hours}h ago"
        val days = hours / 24L
        return "${days}d ago"
    }
}
