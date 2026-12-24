import Foundation

struct AppTheme: Identifiable, Equatable {
    let id: String
    let name: String
    let isDark: Bool
    let window: String
    let sidebar: String
    let bar: String
    let header: String
    let accent: String
    let terminalBackground: String
    let terminalForeground: String

    static let light: [AppTheme] = [
        AppTheme(id: "paper", name: "Paper", isDark: false, window: "#F5F5F7", sidebar: "#ECECEF", bar: "#FFFFFF", header: "#E8E8EC", accent: "#0A6CFF", terminalBackground: "#FFFFFF", terminalForeground: "#1F2328"),
        AppTheme(id: "sand", name: "Sand", isDark: false, window: "#F6F1E7", sidebar: "#EDE4D3", bar: "#FBF7EF", header: "#E9DFCB", accent: "#B5651D", terminalBackground: "#FBF7EF", terminalForeground: "#3B3024"),
        AppTheme(id: "mint", name: "Mint", isDark: false, window: "#EEF7F2", sidebar: "#DDEFE5", bar: "#F7FCF9", header: "#D5EADF", accent: "#1F9D6B", terminalBackground: "#F7FCF9", terminalForeground: "#1D3329"),
        AppTheme(id: "sky", name: "Sky", isDark: false, window: "#EEF4FB", sidebar: "#DCE8F6", bar: "#F7FAFE", header: "#D3E2F3", accent: "#2F6FD0", terminalBackground: "#F7FAFE", terminalForeground: "#1B2A3D"),
        AppTheme(id: "blossom", name: "Blossom", isDark: false, window: "#FBF0F3", sidebar: "#F4DEE5", bar: "#FEF8FA", header: "#F0D5DD", accent: "#C2477A", terminalBackground: "#FEF8FA", terminalForeground: "#3A2230"),
    ]

    static let dark: [AppTheme] = [
        AppTheme(id: "graphite", name: "Graphite", isDark: true, window: "#1E1E24", sidebar: "#25252C", bar: "#2A2A32", header: "#2C2C34", accent: "#5B9DFF", terminalBackground: "#1E1E24", terminalForeground: "#E5E5E5"),
        AppTheme(id: "midnight", name: "Midnight", isDark: true, window: "#0F1626", sidebar: "#141D31", bar: "#18233B", header: "#1B2742", accent: "#6CA8FF", terminalBackground: "#0F1626", terminalForeground: "#DCE6F5"),
        AppTheme(id: "forest", name: "Forest", isDark: true, window: "#101A15", sidebar: "#15231C", bar: "#192A21", header: "#1C3026", accent: "#4CC38A", terminalBackground: "#101A15", terminalForeground: "#DDEBE2"),
        AppTheme(id: "plum", name: "Plum", isDark: true, window: "#1B1322", sidebar: "#241A2E", bar: "#2A1F36", header: "#30233D", accent: "#B58CFF", terminalBackground: "#1B1322", terminalForeground: "#E9E0F2"),
        AppTheme(id: "ember", name: "Ember", isDark: true, window: "#1F1512", sidebar: "#2A1C17", bar: "#31211B", header: "#38261F", accent: "#FF8A4C", terminalBackground: "#1F1512", terminalForeground: "#F2E4DC"),
    ]

    static let all = light + dark

    // Until the user picks a theme the app keeps following the system
    // appearance, as it did before themes existed.
    static func resolve(id: String?, systemIsDark: Bool) -> AppTheme {
        all.first { $0.id == id } ?? (systemIsDark ? dark[0] : light[0])
    }
}

enum BarStyle: String, CaseIterable, Identifiable {
    case liquidGlass
    case solid

    var id: String { rawValue }

    /// The opacity slider, in percent. Its top end is the solid style, so
    /// glass itself stops one step below.
    static let opacityRange: ClosedRange<Double> = 10...100
    static let solidOpacity: Double = 100
    static let defaultGlassOpacity: Double = 40

    static func clampedOpacity(_ percent: Double) -> Double {
        min(max(percent.rounded(), opacityRange.lowerBound), opacityRange.upperBound)
    }

    /// A stored glass opacity, or the default when it is missing or not glass.
    static func glassOpacity(stored percent: Double?) -> Double {
        guard let percent else { return defaultGlassOpacity }
        let clamped = clampedOpacity(percent)
        return clamped < solidOpacity ? clamped : defaultGlassOpacity
    }

    func opacity(glassOpacity percent: Double) -> Double {
        self == .liquidGlass ? Self.clampedOpacity(percent) / 100 : 1
    }

    var label: String {
        self == .liquidGlass ? Strings.Themes.liquidGlass : Strings.Themes.solid
    }
}

enum TerminalBackgroundMode: String, CaseIterable, Identifiable {
    case light
    case dark
    case theme
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: return Strings.Themes.terminalLight
        case .dark: return Strings.Themes.terminalDark
        case .theme: return Strings.Themes.terminalUseTheme
        case .custom: return Strings.Themes.terminalCustom
        }
    }
}

/// The font xterm.js draws with, as a CSS font-family list.
enum TerminalFont {
    static let defaultFamily = "Menlo"

    /// A font that ships inside the app, so it is offered even when it is
    /// not installed on the Mac. Each one sits next to its license file.
    struct Bundled: Equatable {
        let family: String
        let files: [String]
    }

    static let bundled = [
        Bundled(family: "Monaspace Neon Var", files: ["MonaspaceNeonVar.ttf"]),
        Bundled(family: "Comic Mono", files: ["ComicMono.ttf", "ComicMono-Bold.ttf"]),
        Bundled(family: "Montserrat", files: ["MontserratVar.ttf"]),
    ]

    /// A font that is not fixed-width. The terminal still draws on a grid,
    /// so every character gets a cell this wide, in ems.
    struct Proportional: Equatable {
        let family: String
        let cellWidthEm: Double
    }

    static let proportional = [
        // As wide as Comic Sans's own frame lines, so they join up. Only m
        // and some capitals are wider than the cell.
        Proportional(family: "Comic Sans MS", cellWidthEm: 0.70),
        // Fits every lowercase letter except m and w.
        Proportional(family: "Montserrat", cellWidthEm: 0.68),
    ]

    /// The family terminal.html defines for frame lines stretched to the
    /// cell of a font that is not fixed-width.
    static let boxDrawingFamily = "CodeStation Box Drawing"

    static func cellWidthEm(for family: String?) -> Double? {
        proportional.first { $0.family == family }?.cellWidthEm
    }

    private static let fallbacks = ["Menlo", "Monaco", "Courier New"]
    private static let genericFamily = "monospace"

    /// The picked family first, then the fallbacks for glyphs it lacks.
    static func cssFontFamily(_ family: String?) -> String {
        let picked = family.map { [$0] } ?? []
        let boxDrawing = cellWidthEm(for: family) == nil ? [] : [boxDrawingFamily]
        let names = picked + boxDrawing + fallbacks.filter { $0 != family }
        return (names.map(quoted) + [genericFamily]).joined(separator: ", ")
    }

    /// What the font picker lists: the default and the bundled fonts always,
    /// no duplicates, sorted.
    static func families(installed: [String]) -> [String] {
        Set(installed + [defaultFamily] + bundled.map(\.family))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private static func quoted(_ name: String) -> String {
        let escaped = name
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}

/// The colors handed to xterm.js. Keys match xterm's ITheme.
struct TerminalPalette: Equatable {
    static let recentColorsLimit = 5

    let background: String
    let foreground: String
    let selectionBackground: String
    let ansi: [String: String]

    static let dark = TerminalPalette(
        background: "#1e1e24",
        foreground: "#e5e5e5",
        selectionBackground: darkSelection,
        ansi: darkANSI
    )

    static let light = TerminalPalette(
        background: "#ffffff",
        foreground: "#1f2328",
        selectionBackground: lightSelection,
        ansi: lightANSI
    )

    /// `textColor` replaces the text color of whichever background is in use.
    static func palette(
        mode: TerminalBackgroundMode,
        theme: AppTheme,
        customBackground: String? = nil,
        textColor: String? = nil
    ) -> TerminalPalette {
        let base = background(mode: mode, theme: theme, customBackground: customBackground)
        guard let textColor else { return base }
        return TerminalPalette(
            background: base.background,
            foreground: textColor,
            selectionBackground: base.selectionBackground,
            ansi: base.ansi
        )
    }

    private static func background(mode: TerminalBackgroundMode, theme: AppTheme, customBackground: String?) -> TerminalPalette {
        switch mode {
        case .light:
            return light
        case .dark:
            return dark
        case .theme:
            return TerminalPalette(
                background: theme.terminalBackground,
                foreground: theme.terminalForeground,
                selectionBackground: theme.isDark ? darkSelection : lightSelection,
                ansi: theme.isDark ? darkANSI : lightANSI
            )
        case .custom:
            guard let customBackground else { return dark }
            let isDark = AppColors.isDark(hex: customBackground)
            return TerminalPalette(
                background: customBackground,
                foreground: isDark ? dark.foreground : light.foreground,
                selectionBackground: isDark ? darkSelection : lightSelection,
                ansi: isDark ? darkANSI : lightANSI
            )
        }
    }

    var javaScriptObject: String {
        var theme = ansi
        theme["background"] = background
        theme["foreground"] = foreground
        theme["cursor"] = foreground
        theme["cursorAccent"] = background
        theme["selectionBackground"] = selectionBackground
        let data = (try? JSONSerialization.data(withJSONObject: theme, options: [.sortedKeys])) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    private static let darkSelection = "rgba(255, 255, 255, 0.25)"
    private static let lightSelection = "rgba(0, 0, 0, 0.18)"

    private static let darkANSI = [
        "black": "#000000", "red": "#cd3131", "green": "#0dbc79", "yellow": "#e5e510",
        "blue": "#2472c8", "magenta": "#bc3fbc", "cyan": "#11a8cd", "white": "#e5e5e5",
        "brightBlack": "#666666", "brightRed": "#f14c4c", "brightGreen": "#23d18b", "brightYellow": "#f5f543",
        "brightBlue": "#3b8eea", "brightMagenta": "#d670d6", "brightCyan": "#29b8db", "brightWhite": "#e5e5e5",
    ]

    private static let lightANSI = [
        "black": "#000000", "red": "#cd3131", "green": "#107c10", "yellow": "#949800",
        "blue": "#0451a5", "magenta": "#bc05bc", "cyan": "#0598bc", "white": "#555555",
        "brightBlack": "#666666", "brightRed": "#cd3131", "brightGreen": "#14a514", "brightYellow": "#b5ba00",
        "brightBlue": "#0451a5", "brightMagenta": "#bc05bc", "brightCyan": "#0598bc", "brightWhite": "#a5a5a5",
    ]
}
