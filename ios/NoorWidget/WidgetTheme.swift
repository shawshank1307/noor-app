import SwiftUI

struct WidgetTheme {
    let id: String
    let bgTop: Color
    let bgBottom: Color
    let receivedBubble: Color
    let sentBubble: Color
    let accentGold: Color
    let highlightRed: Color
    let textPrimary: Color
    let textSecondary: Color
    let timePillBg: Color

    static func forId(_ id: String?) -> WidgetTheme {
        switch id {
        case "wada_diamine_naples":
            return WidgetTheme(
                id: "wada_diamine_naples",
                bgTop: Color(hex: 0xFBF5EC),
                bgBottom: Color(hex: 0xF3EADB),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0x1E5B45),
                accentGold: Color(hex: 0xC9972B),
                highlightRed: Color(hex: 0x1E5B45),
                textPrimary: Color(hex: 0x1E2622),
                textSecondary: Color(hex: 0x4D5E55),
                timePillBg: Color(hex: 0x1E2622).opacity(0.74)
            )
        case "wada_vandyke_turquoise":
            return WidgetTheme(
                id: "wada_vandyke_turquoise",
                bgTop: Color(hex: 0xF4FAF7),
                bgBottom: Color(hex: 0xE7F2EC),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0x962939),
                accentGold: Color(hex: 0xC9972B),
                highlightRed: Color(hex: 0x962939),
                textPrimary: Color(hex: 0x23181A),
                textSecondary: Color(hex: 0x5A4B4E),
                timePillBg: Color(hex: 0x23181A).opacity(0.72)
            )
        case "wada_candlelight_night":
            return WidgetTheme(
                id: "wada_candlelight_night",
                bgTop: Color(hex: 0x130D0F),
                bgBottom: Color(hex: 0x0C0709),
                receivedBubble: Color(hex: 0x241A1D),
                sentBubble: Color(hex: 0xC23A55),
                accentGold: Color(hex: 0xE4BB62),
                highlightRed: Color(hex: 0xC23A55),
                textPrimary: Color(hex: 0xF8EDE8),
                textSecondary: Color(hex: 0xBBA8A6),
                timePillBg: Color(hex: 0x130D0F).opacity(0.84)
            )
        default:
            return WidgetTheme(
                id: "wada_pompeian_ivory",
                bgTop: Color(hex: 0xFBF5EC),
                bgBottom: Color(hex: 0xF3EADB),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0xA3182F),
                accentGold: Color(hex: 0xC9972B),
                highlightRed: Color(hex: 0xA3182F),
                textPrimary: Color(hex: 0x2B1A1F),
                textSecondary: Color(hex: 0x6A5558),
                timePillBg: Color(hex: 0x2B1A1F).opacity(0.72)
            )
        }
    }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}
