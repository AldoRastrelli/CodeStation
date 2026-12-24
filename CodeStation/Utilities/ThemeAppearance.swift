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
    var isSeeThrough: Bool { barOpacity < 1 }
    var colorScheme: ColorScheme { theme.isDark ? .dark : .light }
}

extension TerminalFont {
    /// Makes the bundled fonts usable by the app's own views, such as the
    /// preview in Themes. The terminal page loads the same files by itself.
    /// Returns false when a font file is missing from the bundle.
    @discardableResult
    static func registerBundledFonts(in bundle: Bundle = .main) -> Bool {
        let urls = bundled.flatMap(\.files).map { bundle.url(forResource: $0, withExtension: nil) }
        for url in urls.compactMap({ $0 }) {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return !urls.contains(nil)
    }

    /// The fonts on this Mac the terminal can use: every fixed-width one,
    /// plus the ones it has a cell width for.
    static var installedFamilies: [String] {
        let manager = NSFontManager.shared
        return manager.availableFontFamilies.filter { family in
            cellWidthEm(for: family) != nil
                || manager.font(withFamily: family, traits: [], weight: Constants.regularWeight, size: Constants.probeSize)?.isFixedPitch == true
        }
    }

    private enum Constants {
        static let regularWeight = 5
        static let probeSize: CGFloat = 12
    }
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

/// Makes the window itself transparent, so the bars drawn with a
/// translucent theme color show what is behind the window, unblurred.
struct SeeThroughWindow: NSViewRepresentable {
    let isSeeThrough: Bool

    static func configure(_ window: NSWindow, isSeeThrough: Bool) {
        guard window.isOpaque == isSeeThrough else { return }
        window.isOpaque = !isSeeThrough
        window.backgroundColor = isSeeThrough ? .clear : .windowBackgroundColor
        window.invalidateShadow()
    }

    func makeNSView(context: Context) -> WindowView {
        let view = WindowView()
        view.isSeeThrough = isSeeThrough
        return view
    }

    func updateNSView(_ nsView: WindowView, context: Context) {
        nsView.isSeeThrough = isSeeThrough
    }

    final class WindowView: NSView {
        var isSeeThrough = false {
            didSet { applyToWindow() }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            applyToWindow()
        }

        private func applyToWindow() {
            guard let window else { return }
            SeeThroughWindow.configure(window, isSeeThrough: isSeeThrough)
        }
    }
}

/// A gray pill, so a button stands out from the bar in every theme.
struct BarButtonStyle: ButtonStyle {
    private enum Constants {
        static let horizontalPadding: CGFloat = 10
        static let verticalPadding: CGFloat = 5
        static let fillOpacity: Double = 0.28
        static let pressedFillOpacity: Double = 0.45
        static let disabledOpacity: Double = 0.5
    }

    @SwiftUI.Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.vertical, Constants.verticalPadding)
            .background(
                Color.gray.opacity(configuration.isPressed ? Constants.pressedFillOpacity : Constants.fillOpacity),
                in: Capsule()
            )
            .opacity(isEnabled ? 1 : Constants.disabledOpacity)
            .contentShape(Capsule())
    }
}
