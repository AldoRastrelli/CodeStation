import SwiftUI

/// The active theme as views read it from the SwiftUI environment.
struct ThemeAppearance: Equatable {
    var theme: AppTheme
    var barStyle: BarStyle
    var glassOpacity: Double = BarStyle.defaultGlassOpacity

    var windowColor: Color { AppColors.color(hex: theme.window) }
    var headerColor: Color { AppColors.color(hex: theme.header) }
    var accentColor: Color { AppColors.color(hex: theme.accent) }
    var barOpacity: Double { barStyle.opacity(glassOpacity: glassOpacity) }
    var barColor: Color { AppColors.color(hex: theme.bar).opacity(barOpacity) }
    var sidebarColor: Color { AppColors.color(hex: theme.sidebar).opacity(barOpacity) }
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

/// The fill behind the top bar and the sidebar. Glass tints a blur of
/// whatever is behind the window; solid covers it completely.
struct ThemedBarBackground: View {
    let color: Color
    let barStyle: BarStyle

    var body: some View {
        ZStack {
            if barStyle == .liquidGlass {
                BehindWindowBlur()
            }
            color
        }
    }
}

struct BehindWindowBlur: NSViewRepresentable {
    static func makeBlurView() -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        // The window-background materials are close to opaque and read as
        // flat gray. The HUD material is the see-through one.
        view.material = .hudWindow
        // Stays glass when the window is not the active one.
        view.state = .active
        return view
    }

    func makeNSView(context: Context) -> NSVisualEffectView {
        Self.makeBlurView()
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
