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

    private func makeSUT(themeID: String? = nil, barStyle: String? = nil, terminalBackground: String? = nil, glassOpacity: Double? = nil) throws -> AppViewModel {
        let vm = AppViewModel()
        var snapshot = vm.makeSnapshot()
        snapshot.themeID = themeID
        snapshot.barStyle = barStyle
        snapshot.glassOpacity = glassOpacity
        snapshot.terminalBackground = terminalBackground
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
    }
}
