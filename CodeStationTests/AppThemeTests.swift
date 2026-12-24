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

    func testOpacitySliderGoesFromTenToAHundredPercent() {
        XCTAssertEqual(BarStyle.opacityRange, 10...100)
        XCTAssertEqual(BarStyle.solidOpacity, 100)
    }

    func testLiquidGlassStartsAtFortyPercent() {
        XCTAssertEqual(BarStyle.defaultGlassOpacity, 40)
    }

    func testLiquidGlassUsesTheChosenOpacity() {
        XCTAssertEqual(BarStyle.liquidGlass.opacity(glassOpacity: 10), 0.1)
        XCTAssertEqual(BarStyle.liquidGlass.opacity(glassOpacity: 40), 0.4)
    }

    func testOpacityIsClampedAndRounded() {
        XCTAssertEqual(BarStyle.clampedOpacity(3), 10)
        XCTAssertEqual(BarStyle.clampedOpacity(250), 100)
        XCTAssertEqual(BarStyle.clampedOpacity(42.4), 42)
    }

    func testStoredGlassOpacityFallsBackToTheDefault() {
        XCTAssertEqual(BarStyle.glassOpacity(stored: nil), 40)
        XCTAssertEqual(BarStyle.glassOpacity(stored: 100), 40)
        XCTAssertEqual(BarStyle.glassOpacity(stored: 25), 25)
        XCTAssertEqual(BarStyle.glassOpacity(stored: 0), 10)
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
        XCTAssertEqual(TerminalBackgroundMode.allCases.map(\.label), ["Light", "Dark", "Use theme's", "Custom"])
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

    func testTerminalPageCanChangeItsFont() throws {
        let url = try XCTUnwrap(Bundle(for: AppViewModel.self).url(forResource: "terminal", withExtension: "html"))
        XCTAssertTrue(try String(contentsOf: url, encoding: .utf8).contains("window.setFontFamily = function"))
    }

    // MARK: - Custom terminal colors

    func testCustomDarkBackgroundGetsLightTextAndTheDarkColors() {
        let palette = TerminalPalette.palette(mode: .custom, theme: AppTheme.light[0], customBackground: "#102A43")
        XCTAssertEqual(palette.background, "#102A43")
        XCTAssertEqual(palette.foreground, TerminalPalette.dark.foreground)
        XCTAssertEqual(palette.ansi, TerminalPalette.dark.ansi)
        XCTAssertEqual(palette.selectionBackground, TerminalPalette.dark.selectionBackground)
    }

    func testCustomLightBackgroundGetsDarkTextAndTheLightColors() {
        let palette = TerminalPalette.palette(mode: .custom, theme: AppTheme.dark[0], customBackground: "#FFF4D6")
        XCTAssertEqual(palette.background, "#FFF4D6")
        XCTAssertEqual(palette.foreground, TerminalPalette.light.foreground)
        XCTAssertEqual(palette.ansi, TerminalPalette.light.ansi)
    }

    func testCustomWithoutAColorFallsBackToDark() {
        XCTAssertEqual(TerminalPalette.palette(mode: .custom, theme: AppTheme.light[0]), .dark)
    }

    func testCustomBackgroundIsIgnoredInTheOtherModes() {
        XCTAssertEqual(TerminalPalette.palette(mode: .light, theme: AppTheme.dark[0], customBackground: "#102A43"), .light)
    }

    func testTextColorReplacesTheForegroundInEveryMode() {
        for mode in TerminalBackgroundMode.allCases {
            let plain = TerminalPalette.palette(mode: mode, theme: AppTheme.dark[1], customBackground: "#102A43")
            let colored = TerminalPalette.palette(mode: mode, theme: AppTheme.dark[1], customBackground: "#102A43", textColor: "#FFD166")
            XCTAssertEqual(colored.foreground, "#FFD166", "\(mode)")
            XCTAssertEqual(colored.background, plain.background, "\(mode)")
            XCTAssertEqual(colored.ansi, plain.ansi, "\(mode)")
        }
    }

    func testTextColorAlsoColorsTheCursor() throws {
        let palette = TerminalPalette.palette(mode: .dark, theme: AppTheme.dark[0], textColor: "#FFD166")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(palette.javaScriptObject.utf8)) as? [String: String])
        XCTAssertEqual(object["foreground"], "#FFD166")
        XCTAssertEqual(object["cursor"], "#FFD166")
    }

    // MARK: - Terminal font

    func testDefaultFontListIsTheFallbacks() {
        XCTAssertEqual(TerminalFont.cssFontFamily(nil), "\"Menlo\", \"Monaco\", \"Courier New\", monospace")
    }

    func testPickedFontComesFirstAndKeepsTheFallbacks() {
        XCTAssertEqual(TerminalFont.cssFontFamily("PT Mono"), "\"PT Mono\", \"Menlo\", \"Monaco\", \"Courier New\", monospace")
    }

    func testPickedFallbackIsNotListedTwice() {
        XCTAssertEqual(TerminalFont.cssFontFamily("Monaco"), "\"Monaco\", \"Menlo\", \"Courier New\", monospace")
    }

    func testFontNameQuotesAreEscaped() {
        XCTAssertTrue(TerminalFont.cssFontFamily("My \"Mono\" \\ Font").hasPrefix("\"My \\\"Mono\\\" \\\\ Font\", "))
    }

    func testFontFamiliesAreSortedUniqueAndIncludeTheBuiltInOnes() {
        XCTAssertEqual(
            TerminalFont.families(installed: ["PT Mono", "andale Mono", "PT Mono", "Menlo"]),
            ["andale Mono", "Comic Mono", "Menlo", "Monaspace Neon Var", "Montserrat", "PT Mono"]
        )
    }

    func testFixedWidthFontsHaveNoCellWidth() {
        XCTAssertNil(TerminalFont.cellWidthEm(for: nil))
        XCTAssertNil(TerminalFont.cellWidthEm(for: "Menlo"))
        XCTAssertNil(TerminalFont.cellWidthEm(for: "Comic Mono"))
    }

    func testFontsThatAreNotFixedWidthHaveACellWidth() {
        XCTAssertEqual(TerminalFont.cellWidthEm(for: "Comic Sans MS"), 0.70)
        XCTAssertEqual(TerminalFont.cellWidthEm(for: "Montserrat"), 0.68)
    }

    func testCellWidthsAreNarrowerThanAnEm() {
        for font in TerminalFont.proportional {
            XCTAssertTrue((0.4..<1).contains(font.cellWidthEm), font.family)
        }
    }

    func testFontThatIsNotFixedWidthGetsStretchedFrameLinesRightAfterIt() {
        XCTAssertEqual(
            TerminalFont.cssFontFamily("Montserrat"),
            "\"Montserrat\", \"CodeStation Box Drawing\", \"Menlo\", \"Monaco\", \"Courier New\", monospace"
        )
    }

    func testTerminalPageDefinesTheStretchedFrameLinesFamily() throws {
        let url = try XCTUnwrap(Bundle(for: AppViewModel.self).url(forResource: "terminal", withExtension: "html"))
        let page = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(page.contains("family: '\(TerminalFont.boxDrawingFamily)'"))
    }

    func testBundledFontsShipWithTheirLicenses() {
        let bundle = Bundle(for: AppViewModel.self)
        for file in TerminalFont.bundled.flatMap(\.files) {
            XCTAssertNotNil(bundle.url(forResource: file, withExtension: nil), file)
        }
        XCTAssertNotNil(bundle.url(forResource: "MonaspaceNeon-LICENSE", withExtension: "txt"))
        XCTAssertNotNil(bundle.url(forResource: "ComicMono-LICENSE", withExtension: "txt"))
        XCTAssertNotNil(bundle.url(forResource: "Montserrat-LICENSE", withExtension: "txt"))
    }

    func testBundledFontsAreRegisteredUnderTheirFamilyNames() {
        XCTAssertTrue(TerminalFont.registerBundledFonts(in: Bundle(for: AppViewModel.self)))
        for font in TerminalFont.bundled {
            XCTAssertNotNil(NSFontManager.shared.availableMembers(ofFontFamily: font.family), font.family)
        }
    }

    func testBundledFontsAreFixedWidthUnlessTheyHaveACellWidth() {
        TerminalFont.registerBundledFonts(in: Bundle(for: AppViewModel.self))
        for font in TerminalFont.bundled {
            let hasCellWidth = TerminalFont.cellWidthEm(for: font.family) != nil
            XCTAssertEqual(NSFont(name: font.family, size: 12)?.isFixedPitch, !hasCellWidth, font.family)
        }
    }

    func testMissingBundledFontsAreReported() {
        XCTAssertFalse(TerminalFont.registerBundledFonts(in: Bundle(for: AppThemeTests.self)))
    }

    func testTerminalPageLoadsEveryBundledFontFromItsFile() throws {
        let url = try XCTUnwrap(Bundle(for: AppViewModel.self).url(forResource: "terminal", withExtension: "html"))
        let page = try String(contentsOf: url, encoding: .utf8)
        for font in TerminalFont.bundled {
            XCTAssertTrue(page.contains("font-family: \"\(font.family)\""), font.family)
            for file in font.files {
                XCTAssertTrue(page.contains("url(\"\(file)\")"), file)
            }
        }
    }

    func testInstalledFamiliesIncludeTheDefault() {
        XCTAssertTrue(TerminalFont.installedFamilies.contains(TerminalFont.defaultFamily))
    }

    func testInstalledFamiliesLeaveOutOtherFontsThatAreNotFixedWidth() {
        XCTAssertFalse(TerminalFont.installedFamilies.contains("Helvetica"))
    }

    func testInstalledFamiliesOfferBundledFontsThatAreNotFixedWidth() {
        TerminalFont.registerBundledFonts(in: Bundle(for: AppViewModel.self))
        XCTAssertTrue(TerminalFont.installedFamilies.contains("Montserrat"))
    }
}
