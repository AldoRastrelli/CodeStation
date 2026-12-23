import SwiftUI

enum AppColors {
    // System colors offered for the environment star icon in Color Preferences.
    static let starColors = [
        "yellow", "orange", "red", "pink",
        "purple", "indigo", "blue", "cyan",
        "teal", "mint", "green", "gray",
    ]

    static let defaultStarColor = "yellow"

    static func color(named name: String, default fallback: Color = .yellow) -> Color {
        switch name {
        case "blue": return .blue
        case "red": return .red
        case "green": return .green
        case "purple": return .purple
        case "orange": return .orange
        case "pink": return .pink
        case "yellow": return .yellow
        case "teal": return .teal
        case "indigo": return .indigo
        case "mint": return .mint
        case "cyan": return .cyan
        case "gray": return .gray
        default: return fallback
        }
    }

    static func rgb(hex: String) -> (red: Double, green: Double, blue: Double)? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return (
            Double((value >> 16) & 0xFF) / 255,
            Double((value >> 8) & 0xFF) / 255,
            Double(value & 0xFF) / 255
        )
    }

    static func color(hex: String, default fallback: Color = .gray) -> Color {
        guard let rgb = rgb(hex: hex) else { return fallback }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}
