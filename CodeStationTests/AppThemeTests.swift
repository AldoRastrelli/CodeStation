import XCTest
import SwiftUI
@testable import CodeStation

final class AppThemeTests: XCTestCase {

    // MARK: - Catalog

    func testFiveLightAndFiveDarkThemes() {
        XCTAssertEqual(AppTheme.light.count, 5)
        XCTAssertEqual(AppTheme.dark.count, 5)
        XCTAssertTrue(AppTheme.light.allSatisfy { !$0.isDark })
        XCTAssertTrue(AppTheme.dark.allSatisfy { $0.isDark })
    }

    func testThemeIDsAndNamesAreUnique() {
        XCTAssertEqual(Set(AppTheme.all.map(\.id)).count, AppTheme.all.count)
        XCTAssertEqual(Set(AppTheme.all.map(\.name)).count, AppTheme.all.count)
    }

    func testEveryThemeColorIsAValidHex() {
        for theme in AppTheme.all {
            let colors = [theme.window, theme.sidebar, theme.bar, theme.header, theme.accent, theme.terminalBackground, theme.terminalForeground]
            for hex in colors {
                XCTAssertNotNil(AppColors.rgb(hex: hex), "\(theme.name): \(hex)")
            }
        }
    }

    func testThemeBrightnessMatchesItsGroup() throws {
        for theme in AppTheme.all {
            let window = try XCTUnwrap(AppColors.rgb(hex: theme.window))
            let brightness = (window.red + window.green + window.blue) / 3
            XCTAssertEqual(brightness < 0.5, theme.isDark, theme.name)
        }
    }

    func testTerminalTextIsReadableOnEveryThemeTerminal() throws {
        for theme in AppTheme.all {
            let background = try XCTUnwrap(AppColors.rgb(hex: theme.terminalBackground))
            let foreground = try XCTUnwrap(AppColors.rgb(hex: theme.terminalForeground))
            let contrast = abs((background.red + background.green + background.blue) - (foreground.red + foreground.green + foreground.blue)) / 3
            XCTAssertGreaterThan(contrast, 0.5, theme.name)
        }
    }

    // MARK: - Resolve

    func testResolveFindsAThemeByID() {
        XCTAssertEqual(AppTheme.resolve(id: "plum", systemIsDark: false).name, "Plum")
    }

    func testResolveFollowsTheSystemWithoutAChoice() {
        XCTAssertEqual(AppTheme.resolve(id: nil, systemIsDark: true), AppTheme.dark[0])
        XCTAssertEqual(AppTheme.resolve(id: nil, systemIsDark: false), AppTheme.light[0])
    }

    func testResolveFollowsTheSystemForAnUnknownID() {
        XCTAssertEqual(AppTheme.resolve(id: "gone", systemIsDark: true), AppTheme.dark[0])
    }

    func testDefaultDarkThemeKeepsTheOriginalTerminalColor() {
        XCTAssertEqual(AppTheme.dark[0].terminalBackground.lowercased(), "#1e1e24")
    }

    // MARK: - Bar style

    func testGlassOpacityGoesFromTenToAHundredPercent() {
        XCTAssertEqual(BarStyle.glassOpacityRange, 10...100)
        XCTAssertEqual(BarStyle.defaultGlassOpacity, 60)
    }

    func testLiquidGlassUsesTheChosenOpacity() {
        XCTAssertEqual(BarStyle.liquidGlass.opacity(glassOpacity: 10), 0.1)
        XCTAssertEqual(BarStyle.liquidGlass.opacity(glassOpacity: 60), 0.6)
        XCTAssertEqual(BarStyle.liquidGlass.opacity(glassOpacity: 100), 1)
    }

    func testGlassOpacityIsClampedAndRounded() {
        XCTAssertEqual(BarStyle.clampedGlassOpacity(3), 10)
        XCTAssertEqual(BarStyle.clampedGlassOpacity(250), 100)
        XCTAssertEqual(BarStyle.clampedGlassOpacity(42.4), 42)
    }

    func testGlassMakesTheWindowTransparent() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: true)

        SeeThroughWindow.configure(window, isSeeThrough: true)

        XCTAssertFalse(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .clear)
    }

    func testSolidPutsTheWindowBackgroundBack() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: true)
        SeeThroughWindow.configure(window, isSeeThrough: true)

        SeeThroughWindow.configure(window, isSeeThrough: false)

        XCTAssertTrue(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .windowBackgroundColor)
    }

    func testOnlyTranslucentBarsNeedASeeThroughWindow() {
        let theme = AppTheme.dark[0]
        XCTAssertTrue(ThemeAppearance(theme: theme, barStyle: .liquidGlass, glassOpacity: 40).isSeeThrough)
        XCTAssertFalse(ThemeAppearance(theme: theme, barStyle: .liquidGlass, glassOpacity: 100).isSeeThrough)
        XCTAssertFalse(ThemeAppearance(theme: theme, barStyle: .solid, glassOpacity: 40).isSeeThrough)
    }

    func testSolidIsFullyOpaqueWhateverTheSlider() {
        XCTAssertEqual(BarStyle.solid.opacity(glassOpacity: 10), 1)
    }

    func testBarStyleLabels() {
        XCTAssertEqual(BarStyle.liquidGlass.label, "Liquid glass")
        XCTAssertEqual(BarStyle.solid.label, "Solid")
    }

    // MARK: - Terminal background

    func testTerminalBackgroundLabels() {
        XCTAssertEqual(TerminalBackgroundMode.allCases.map(\.label), ["Light", "Dark", "Use theme's"])
    }

    func testLightAndDarkModesIgnoreTheTheme() {
        let plum = AppTheme.resolve(id: "plum", systemIsDark: false)
        XCTAssertEqual(TerminalPalette.palette(mode: .light, theme: plum), .light)
        XCTAssertEqual(TerminalPalette.palette(mode: .dark, theme: plum), .dark)
    }

    func testThemeModeUsesTheThemeTerminalColors() {
        let sand = AppTheme.resolve(id: "sand", systemIsDark: true)
        let palette = TerminalPalette.palette(mode: .theme, theme: sand)
        XCTAssertEqual(palette.background, sand.terminalBackground)
        XCTAssertEqual(palette.foreground, sand.terminalForeground)
        XCTAssertEqual(palette.ansi, TerminalPalette.light.ansi)
    }

    func testThemeModeOnADarkThemeUsesTheDarkANSIColors() {
        let ember = AppTheme.resolve(id: "ember", systemIsDark: false)
        XCTAssertEqual(TerminalPalette.palette(mode: .theme, theme: ember).ansi, TerminalPalette.dark.ansi)
    }

    func testPaletteJavaScriptObjectIsAnXtermTheme() throws {
        let data = Data(TerminalPalette.light.javaScriptObject.utf8)
        let theme = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(theme["background"], "#ffffff")
        XCTAssertEqual(theme["foreground"], "#1f2328")
        XCTAssertEqual(theme["cursor"], "#1f2328")
        XCTAssertEqual(theme["cursorAccent"], "#ffffff")
        XCTAssertNotNil(theme["selectionBackground"])
        XCTAssertEqual(theme.count, 21)
    }

    // MARK: - Appearance

    func testAppearanceColorSchemeFollowsTheTheme() {
        XCTAssertEqual(ThemeAppearance(theme: AppTheme.light[0], barStyle: .solid).colorScheme, .light)
        XCTAssertEqual(ThemeAppearance(theme: AppTheme.dark[0], barStyle: .solid).colorScheme, .dark)
    }

    func testGlassBarsAreTranslucentAndSolidBarsAreNot() {
        let theme = AppTheme.dark[0]
        let glass = ThemeAppearance(theme: theme, barStyle: .liquidGlass, glassOpacity: 30)
        let solid = ThemeAppearance(theme: theme, barStyle: .solid, glassOpacity: 30)
        XCTAssertEqual(glass.barColor, AppColors.color(hex: theme.bar).opacity(0.3))
        XCTAssertEqual(glass.sidebarColor, AppColors.color(hex: theme.sidebar).opacity(0.3))
        XCTAssertEqual(solid.barColor, AppColors.color(hex: theme.bar).opacity(1))
        XCTAssertEqual(solid.sidebarColor, AppColors.color(hex: theme.sidebar).opacity(1))
    }

    func testTerminalPageCanBeRecolored() throws {
        let url = try XCTUnwrap(Bundle(for: AppViewModel.self).url(forResource: "terminal", withExtension: "html"))
        XCTAssertTrue(try String(contentsOf: url, encoding: .utf8).contains("window.setTheme = function"))
    }
}
