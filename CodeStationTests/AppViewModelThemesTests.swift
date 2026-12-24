import XCTest
@testable import CodeStation

// importBackup persists to the save file the whole test run shares, so the
// store is put back after each test.
final class AppViewModelThemesTests: XCTestCase {

    private var savedStoreData: Data?

    override func setUp() {
        super.setUp()
        savedStoreData = try? Data(contentsOf: PersistenceService.saveURL)
    }

    override func tearDown() {
        if let savedStoreData {
            try? savedStoreData.write(to: PersistenceService.saveURL)
        } else {
            try? FileManager.default.removeItem(at: PersistenceService.saveURL)
        }
        super.tearDown()
    }

    private func makeSUT(
        themeID: String? = nil,
        barStyle: String? = nil,
        terminalBackground: String? = nil,
        glassOpacity: Double? = nil,
        configure: (inout StoreSnapshot) -> Void = { _ in }
    ) throws -> AppViewModel {
        let vm = AppViewModel()
        var snapshot = vm.makeSnapshot()
        snapshot.themeID = themeID
        snapshot.barStyle = barStyle
        snapshot.glassOpacity = glassOpacity
        snapshot.terminalBackground = terminalBackground
        snapshot.terminalCustomBackground = nil
        snapshot.terminalTextColor = nil
        snapshot.terminalFontFamily = nil
        snapshot.recentTerminalColors = nil
        configure(&snapshot)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("codestation-themes-\(UUID().uuidString).json")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        try PersistenceService.exportSnapshot(snapshot, to: url)
        try vm.importBackup(from: url)
        return vm
    }

    // MARK: - Defaults

    func testStoreWithoutThemeFieldsKeepsTheOriginalLook() throws {
        let vm = try makeSUT()

        XCTAssertNil(vm.themeID)
        XCTAssertEqual(vm.barStyle, .liquidGlass)
        XCTAssertEqual(vm.glassOpacity, 40)
        XCTAssertEqual(vm.terminalBackgroundMode, .dark)
        XCTAssertEqual(vm.terminalPalette, .dark)
        XCTAssertTrue([AppTheme.light[0], AppTheme.dark[0]].contains(vm.theme))
    }

    func testUnknownStoredValuesFallBackToTheDefaults() throws {
        let vm = try makeSUT(themeID: "gone", barStyle: "frosted", terminalBackground: "neon")

        XCTAssertEqual(vm.barStyle, .liquidGlass)
        XCTAssertEqual(vm.terminalBackgroundMode, .dark)
        XCTAssertTrue([AppTheme.light[0], AppTheme.dark[0]].contains(vm.theme))
    }

    func testSystemIsDarkOnlyWithTheDarkInterfaceStyle() {
        XCTAssertTrue(AppViewModel.systemIsDark(interfaceStyle: "Dark"))
        XCTAssertFalse(AppViewModel.systemIsDark(interfaceStyle: nil))
        XCTAssertFalse(AppViewModel.systemIsDark(interfaceStyle: "Light"))
    }

    // MARK: - Choosing

    func testSetThemeChangesTheThemeAndItsAppearance() throws {
        let vm = try makeSUT()
        let plum = AppTheme.resolve(id: "plum", systemIsDark: false)

        vm.setTheme(plum)

        XCTAssertEqual(vm.theme, plum)
        XCTAssertEqual(vm.themeAppearance, ThemeAppearance(theme: plum, barStyle: .liquidGlass, glassOpacity: 40))
    }

    func testSetBarStyleChangesTheAppearance() throws {
        let vm = try makeSUT()

        vm.setBarStyle(.solid)

        XCTAssertEqual(vm.themeAppearance.barStyle, .solid)
    }

    func testSliderBelowTheTopSetsTheGlassOpacity() throws {
        let vm = try makeSUT()

        vm.setBarOpacityPercent(25)

        XCTAssertEqual(vm.barStyle, .liquidGlass)
        XCTAssertEqual(vm.barOpacityPercent, 25)
        XCTAssertEqual(vm.themeAppearance.barOpacity, 0.25)
    }

    func testSliderAtTheTopPicksSolid() throws {
        let vm = try makeSUT()

        vm.setBarOpacityPercent(100)

        XCTAssertEqual(vm.barStyle, .solid)
        XCTAssertEqual(vm.barOpacityPercent, 100)
        XCTAssertEqual(vm.themeAppearance.barOpacity, 1)
    }

    func testMovingTheSliderOffTheTopGoesBackToLiquidGlass() throws {
        let vm = try makeSUT(barStyle: "solid")

        vm.setBarOpacityPercent(70)

        XCTAssertEqual(vm.barStyle, .liquidGlass)
        XCTAssertEqual(vm.barOpacityPercent, 70)
    }

    func testPickingSolidPutsTheSliderAtTheTop() throws {
        let vm = try makeSUT()
        vm.setBarOpacityPercent(30)

        vm.setBarStyle(.solid)

        XCTAssertEqual(vm.barOpacityPercent, 100)
    }

    func testPickingLiquidGlassStartsAtFortyPercent() throws {
        let vm = try makeSUT(barStyle: "solid")

        vm.setBarStyle(.liquidGlass)

        XCTAssertEqual(vm.barOpacityPercent, 40)
    }

    func testPickingLiquidGlassRestoresTheLastOpacity() throws {
        let vm = try makeSUT()
        vm.setBarOpacityPercent(25)
        vm.setBarOpacityPercent(100)
        XCTAssertEqual(vm.barStyle, .solid)

        vm.setBarStyle(.liquidGlass)

        XCTAssertEqual(vm.barOpacityPercent, 25)
    }

    func testSliderOutsideItsRangeIsClamped() throws {
        let vm = try makeSUT()

        vm.setBarOpacityPercent(2)
        XCTAssertEqual(vm.barOpacityPercent, 10)

        vm.setBarOpacityPercent(400)
        XCTAssertEqual(vm.barStyle, .solid)
    }

    func testGlassOpacityIsSavedAndRestored() throws {
        let vm = try makeSUT(glassOpacity: 35)
        XCTAssertEqual(vm.barOpacityPercent, 35)
        XCTAssertEqual(vm.makeSnapshot().glassOpacity, 35)
    }

    func testLastGlassOpacitySurvivesWhileSolid() throws {
        let vm = try makeSUT(barStyle: "solid", glassOpacity: 35)
        XCTAssertEqual(vm.barOpacityPercent, 100)

        vm.setBarStyle(.liquidGlass)

        XCTAssertEqual(vm.barOpacityPercent, 35)
    }

    func testStoredOpacityThatIsNotGlassFallsBackToForty() throws {
        XCTAssertEqual(try makeSUT(glassOpacity: 100).glassOpacity, 40)
    }

    func testTerminalFollowsTheThemeOnlyWhenAsked() throws {
        let vm = try makeSUT()
        let sand = AppTheme.resolve(id: "sand", systemIsDark: false)
        vm.setTheme(sand)
        XCTAssertEqual(vm.terminalPalette, .dark)

        vm.setTerminalBackgroundMode(.theme)
        XCTAssertEqual(vm.terminalPalette.background, sand.terminalBackground)

        vm.setTerminalBackgroundMode(.light)
        XCTAssertEqual(vm.terminalPalette, .light)
    }

    func testBoardsReadTheTerminalPalette() throws {
        let vm = try makeSUT()
        vm.setTerminalBackgroundMode(.light)
        vm.addEnvironment(name: "Themed")
        let environment = try XCTUnwrap(vm.environments.last)

        XCTAssertEqual(vm.boardViewModel(for: environment).getTerminalPalette?(), .light)
    }

    // MARK: - Persistence

    func testThemeChoicesAreSaved() throws {
        let vm = try makeSUT()
        vm.setTheme(AppTheme.resolve(id: "forest", systemIsDark: false))
        vm.setBarStyle(.solid)
        vm.setTerminalBackgroundMode(.theme)

        let snapshot = vm.makeSnapshot()

        XCTAssertEqual(snapshot.themeID, "forest")
        XCTAssertEqual(snapshot.barStyle, "solid")
        XCTAssertEqual(snapshot.terminalBackground, "theme")
    }

    func testThemeChoicesAreRestored() throws {
        let vm = try makeSUT(themeID: "sky", barStyle: "solid", terminalBackground: "light")

        XCTAssertEqual(vm.theme.name, "Sky")
        XCTAssertEqual(vm.barStyle, .solid)
        XCTAssertEqual(vm.terminalBackgroundMode, .light)
    }

    func testStoreSavedBeforeThemesStillLoads() throws {
        let json = #"{"environments":[],"fontSize":13}"#
        let snapshot = try JSONDecoder().decode(StoreSnapshot.self, from: Data(json.utf8))

        XCTAssertNil(snapshot.themeID)
        XCTAssertNil(snapshot.barStyle)
        XCTAssertNil(snapshot.terminalBackground)
        XCTAssertNil(snapshot.terminalCustomBackground)
        XCTAssertNil(snapshot.terminalTextColor)
        XCTAssertNil(snapshot.terminalFontFamily)
        XCTAssertNil(snapshot.recentTerminalColors)
    }

    // MARK: - Custom terminal colors

    func testTerminalCustomizationsStartEmpty() throws {
        let vm = try makeSUT()

        XCTAssertNil(vm.terminalCustomBackground)
        XCTAssertNil(vm.terminalTextColor)
        XCTAssertNil(vm.terminalFontFamily)
        XCTAssertEqual(vm.recentTerminalColors, [])
    }

    func testPickingABackgroundColorSwitchesToCustom() throws {
        let vm = try makeSUT(terminalBackground: "light")

        vm.setTerminalCustomBackground("#102a43")

        XCTAssertEqual(vm.terminalBackgroundMode, .custom)
        XCTAssertEqual(vm.terminalCustomBackground, "#102A43")
        XCTAssertEqual(vm.terminalPalette.background, "#102A43")
        XCTAssertEqual(vm.terminalPalette.foreground, TerminalPalette.dark.foreground)
    }

    func testInvalidBackgroundColorIsIgnored() throws {
        let vm = try makeSUT(terminalBackground: "light")

        vm.setTerminalCustomBackground("not a color")

        XCTAssertEqual(vm.terminalBackgroundMode, .light)
        XCTAssertNil(vm.terminalCustomBackground)
    }

    func testPickingCustomFirstKeepsTheColorOnScreen() throws {
        let vm = try makeSUT(themeID: "forest", terminalBackground: "theme")
        let before = vm.terminalPalette

        vm.setTerminalBackgroundMode(.custom)

        XCTAssertEqual(vm.terminalCustomBackground, "#101A15")
        XCTAssertEqual(vm.terminalPalette.background.uppercased(), before.background.uppercased())
    }

    func testPickingCustomAgainRestoresTheLastCustomColor() throws {
        let vm = try makeSUT()
        vm.setTerminalCustomBackground("#102A43")

        vm.setTerminalBackgroundMode(.light)
        vm.setTerminalBackgroundMode(.custom)

        XCTAssertEqual(vm.terminalPalette.background, "#102A43")
    }

    func testTextColorOverridesAndAutomaticRestores() throws {
        let vm = try makeSUT(terminalBackground: "dark")

        vm.setTerminalTextColor("#ffd166")
        XCTAssertEqual(vm.terminalTextColor, "#FFD166")
        XCTAssertEqual(vm.terminalPalette.foreground, "#FFD166")
        XCTAssertEqual(vm.terminalPalette.background, TerminalPalette.dark.background)

        vm.setTerminalTextColor(nil)
        XCTAssertNil(vm.terminalTextColor)
        XCTAssertEqual(vm.terminalPalette, .dark)
    }

    func testInvalidTextColorIsIgnored() throws {
        let vm = try makeSUT()
        vm.setTerminalTextColor("#FFD166")

        vm.setTerminalTextColor("yellowish")

        XCTAssertEqual(vm.terminalTextColor, "#FFD166")
    }

    func testFontFamilyIsKeptAndTheDefaultClearsIt() throws {
        let vm = try makeSUT()

        vm.setTerminalFontFamily("PT Mono")
        XCTAssertEqual(vm.terminalFontFamily, "PT Mono")

        vm.setTerminalFontFamily(TerminalFont.defaultFamily)
        XCTAssertNil(vm.terminalFontFamily)
    }

    func testBoardsReadTheTerminalFont() throws {
        let vm = try makeSUT()
        vm.setTerminalFontFamily("PT Mono")
        let environment = vm.addEnvironment(name: "Fonts")

        let board = vm.boardViewModel(for: environment)

        XCTAssertEqual(board.getTerminalFontFamily?(), "PT Mono")
    }

    // MARK: - Recent terminal colors

    func testRecentColorsKeepTheLastFiveNewestFirst() throws {
        let vm = try makeSUT()

        for color in ["#000001", "#000002", "#000003", "#000004", "#000005", "#000006"] {
            vm.rememberTerminalColor(color)
        }

        XCTAssertEqual(vm.recentTerminalColors, ["#000006", "#000005", "#000004", "#000003", "#000002"])
    }

    func testUsingARecentColorAgainMovesItToTheFront() throws {
        let vm = try makeSUT()
        for color in ["#000001", "#000002", "#000003"] {
            vm.rememberTerminalColor(color)
        }

        vm.rememberTerminalColor("#000001")

        XCTAssertEqual(vm.recentTerminalColors, ["#000001", "#000003", "#000002"])
    }

    func testRecentColorsIgnoreSpellingAndInvalidColors() throws {
        let vm = try makeSUT()

        vm.rememberTerminalColor("#abcdef")
        vm.rememberTerminalColor("ABCDEF")
        vm.rememberTerminalColor("nope")

        XCTAssertEqual(vm.recentTerminalColors, ["#ABCDEF"])
    }

    func testTerminalCustomizationsAreSaved() throws {
        let vm = try makeSUT()
        vm.setTerminalCustomBackground("#102A43")
        vm.setTerminalTextColor("#FFD166")
        vm.setTerminalFontFamily("PT Mono")
        vm.rememberTerminalColor("#102A43")

        let snapshot = vm.makeSnapshot()

        XCTAssertEqual(snapshot.terminalBackground, "custom")
        XCTAssertEqual(snapshot.terminalCustomBackground, "#102A43")
        XCTAssertEqual(snapshot.terminalTextColor, "#FFD166")
        XCTAssertEqual(snapshot.terminalFontFamily, "PT Mono")
        XCTAssertEqual(snapshot.recentTerminalColors, ["#102A43"])
    }

    func testTerminalCustomizationsAreRestored() throws {
        let vm = try makeSUT(terminalBackground: "custom") { snapshot in
            snapshot.terminalCustomBackground = "#102a43"
            snapshot.terminalTextColor = "#FFD166"
            snapshot.terminalFontFamily = "PT Mono"
            snapshot.recentTerminalColors = ["#000001", "bad", "#000002", "#000003", "#000004", "#000005", "#000006"]
        }

        XCTAssertEqual(vm.terminalBackgroundMode, .custom)
        XCTAssertEqual(vm.terminalPalette.background, "#102A43")
        XCTAssertEqual(vm.terminalPalette.foreground, "#FFD166")
        XCTAssertEqual(vm.terminalFontFamily, "PT Mono")
        XCTAssertEqual(vm.recentTerminalColors, ["#000001", "#000002", "#000003", "#000004", "#000005"])
    }
}
