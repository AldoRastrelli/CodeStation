import SwiftUI

/// The active theme as views read it from the SwiftUI environment.
struct ThemeAppearance: Equatable {
    var theme: AppTheme
    var barStyle: BarStyle

    var windowColor: Color { AppColors.color(hex: theme.window) }
    var headerColor: Color { AppColors.color(hex: theme.header) }
    var accentColor: Color { AppColors.color(hex: theme.accent) }
    var barColor: Color { AppColors.color(hex: theme.bar).opacity(barStyle.opacity) }
    var sidebarColor: Color { AppColors.color(hex: theme.sidebar).opacity(barStyle.opacity) }
    var colorScheme: ColorScheme { theme.isDark ? .dark : .light }
}

private struct ThemeAppearanceKey: EnvironmentKey {
    static let defaultValue = ThemeAppearance(theme: AppTheme.dark[0], barStyle: .solid)
}

extension EnvironmentValues {
    var themeAppearance: ThemeAppearance {
        get { self[ThemeAppearanceKey.self] }
        set { self[ThemeAppearanceKey.self] = newValue }
    }
}
