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
                bgTopArgb = 0xFFF6F8F3.toInt(),
                bgBottomArgb = 0xFFEAEEE6.toInt(),
                bgTop = Color(0xFFF6F8F3),
                bgBottom = Color(0xFFEAEEE6),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFF1A7444),
                accentGold = Color(0xFFE2B540),
                highlightRed = Color(0xFFA72144),
                textPrimary = Color(0xFF1A2622),
                textSecondary = Color(0xFF4C5E57),
                timePillBg = Color(0x9414211C),
            )
            "wada_vandyke_turquoise" -> WidgetThemeColors(
                id = "wada_vandyke_turquoise",
                bgTopArgb = 0xFFF4FAF7.toInt(),
                bgBottomArgb = 0xFFE7F2EC.toInt(),
                bgTop = Color(0xFFF4FAF7),
                bgBottom = Color(0xFFE7F2EC),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFF82241F),
                accentGold = Color(0xFFF27291),
                highlightRed = Color(0xFF82241F),
                textPrimary = Color(0xFF23181A),
                textSecondary = Color(0xFF5A4B4E),
                timePillBg = Color(0x94211819),
            )
            "wada_brick_sulpher" -> WidgetThemeColors(
                id = "wada_brick_sulpher",
                bgTopArgb = 0xFFFCF9EE.toInt(),
                bgBottomArgb = 0xFFF4EEDC.toInt(),
                bgTop = Color(0xFFFCF9EE),
                bgBottom = Color(0xFFF4EEDC),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFFA84222),
                accentGold = Color(0xFFFDC57E),
                highlightRed = Color(0xFFA84222),
                textPrimary = Color(0xFF261D17),
                textSecondary = Color(0xFF62554B),
                timePillBg = Color(0x94241B14),
            )
            "wada_candlelight_night" -> WidgetThemeColors(
                id = "wada_candlelight_night",
                bgTopArgb = 0xFF191412.toInt(),
                bgBottomArgb = 0xFF120E0D.toInt(),
                bgTop = Color(0xFF191412),
                bgBottom = Color(0xFF120E0D),
                receivedBubble = Color(0xFF2A221F),
                sentBubble = Color(0xFF9E3746),
                accentGold = Color(0xFFD99B52),
                highlightRed = Color(0xFFD96B78),
                textPrimary = Color(0xFFF5EDE3),
                textSecondary = Color(0xFFC2B3A6),
                timePillBg = Color(0xB80E0A09),
            )
            else -> WidgetThemeColors(
                id = "wada_pompeian_ivory",
                bgTopArgb = 0xFFFCF9F2.toInt(),
                bgBottomArgb = 0xFFF3ECE0.toInt(),
                bgTop = Color(0xFFFCF9F2),
                bgBottom = Color(0xFFF3ECE0),
                receivedBubble = Color(0xFFFFFFFF),
                sentBubble = Color(0xFFAB2439),
                accentGold = Color(0xFFE2B540),
                highlightRed = Color(0xFFAB2439),
                textPrimary = Color(0xFF1F1918),
                textSecondary = Color(0xFF5D534D),
                timePillBg = Color(0x941B1513),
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
        if (days == 1L) return "Yesterday"
        if (days < 7L) return "${days}d ago"
        val weeks = days / 7L
        return "${weeks}w ago"
    }
}
