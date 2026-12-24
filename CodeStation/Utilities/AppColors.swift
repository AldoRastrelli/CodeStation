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

    /// "#RRGGBB" in sRGB, or nil for a color that has no RGB form.
    static func hex(from color: NSColor) -> String? {
        guard let rgb = color.usingColorSpace(.sRGB) else { return nil }
        let channels = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
            .map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", channels[0], channels[1], channels[2])
    }

    /// A filled circle of the color. Menus on macOS draw images but not
    /// shapes, so a color offered in a menu label has to be an image.
    static func swatchImage(hex: String, diameter: CGFloat) -> NSImage {
        let size = NSSize(width: diameter, height: diameter)
        let image = NSImage(size: size, flipped: false) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: Constants.swatchBorderWidth / 2, dy: Constants.swatchBorderWidth / 2))
            let rgb = rgb(hex: hex) ?? (0.5, 0.5, 0.5)
            NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1).setFill()
            circle.fill()
            NSColor.gray.withAlphaComponent(Constants.swatchBorderOpacity).setStroke()
            circle.lineWidth = Constants.swatchBorderWidth
            circle.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// The same color written one way, so two spellings compare equal.
    static func normalizedHex(_ hex: String) -> String? {
        guard rgb(hex: hex) != nil else { return nil }
        return "#" + (hex.hasPrefix("#") ? String(hex.dropFirst()) : hex).uppercased()
    }

    /// Whether light text reads better than dark text on this color.
    static func isDark(hex: String) -> Bool {
        guard let rgb = rgb(hex: hex) else { return true }
        let luminance = 0.2126 * rgb.red + 0.7152 * rgb.green + 0.0722 * rgb.blue
        return luminance < Constants.darkLuminanceLimit
    }

    private enum Constants {
        static let darkLuminanceLimit = 0.5
        static let swatchBorderWidth: CGFloat = 1
        static let swatchBorderOpacity: CGFloat = 0.5
    }
}
