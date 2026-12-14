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
                bgTop: Color(hex: 0xF6F8F3),
                bgBottom: Color(hex: 0xEAEEE6),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0x1A7444),
                accentGold: Color(hex: 0xE2B540),
                highlightRed: Color(hex: 0xA72144),
                textPrimary: Color(hex: 0x1A2622),
                textSecondary: Color(hex: 0x4C5E57),
                timePillBg: Color(hex: 0x14211C).opacity(0.58)
            )
        case "wada_vandyke_turquoise":
            return WidgetTheme(
                id: "wada_vandyke_turquoise",
                bgTop: Color(hex: 0xF4FAF7),
                bgBottom: Color(hex: 0xE7F2EC),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0x82241F),
                accentGold: Color(hex: 0xF27291),
                highlightRed: Color(hex: 0x82241F),
                textPrimary: Color(hex: 0x23181A),
                textSecondary: Color(hex: 0x5A4B4E),
                timePillBg: Color(hex: 0x211819).opacity(0.58)
            )
        case "wada_brick_sulpher":
            return WidgetTheme(
                id: "wada_brick_sulpher",
                bgTop: Color(hex: 0xFCF9EE),
                bgBottom: Color(hex: 0xF4EEDC),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0xA84222),
                accentGold: Color(hex: 0xFDC57E),
                highlightRed: Color(hex: 0xA84222),
                textPrimary: Color(hex: 0x261D17),
                textSecondary: Color(hex: 0x62554B),
                timePillBg: Color(hex: 0x241B14).opacity(0.58)
            )
        case "wada_candlelight_night":
            return WidgetTheme(
                id: "wada_candlelight_night",
                bgTop: Color(hex: 0x191412),
                bgBottom: Color(hex: 0x120E0D),
                receivedBubble: Color(hex: 0x2A221F),
                sentBubble: Color(hex: 0x9E3746),
                accentGold: Color(hex: 0xD99B52),
                highlightRed: Color(hex: 0xD96B78),
                textPrimary: Color(hex: 0xF5EDE3),
                textSecondary: Color(hex: 0xC2B3A6),
                timePillBg: Color(hex: 0x0E0A09).opacity(0.72)
            )
        default:
            return WidgetTheme(
                id: "wada_pompeian_ivory",
                bgTop: Color(hex: 0xFCF9F2),
                bgBottom: Color(hex: 0xF3ECE0),
                receivedBubble: Color(hex: 0xFFFFFF),
                sentBubble: Color(hex: 0xAB2439),
                accentGold: Color(hex: 0xE2B540),
                highlightRed: Color(hex: 0xAB2439),
                textPrimary: Color(hex: 0x1F1918),
                textSecondary: Color(hex: 0x5D534D),
                timePillBg: Color(hex: 0x1B1513).opacity(0.58)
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
