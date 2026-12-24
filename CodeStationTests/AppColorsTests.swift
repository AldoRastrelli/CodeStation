import XCTest
import SwiftUI
@testable import CodeStation

final class AppColorsTests: XCTestCase {

    func testDefaultStarColorIsInStarColors() {
        XCTAssertTrue(AppColors.starColors.contains(AppColors.defaultStarColor))
    }

    func testStarColorsHaveNoDuplicates() {
        XCTAssertEqual(AppColors.starColors.count, Set(AppColors.starColors).count)
    }

    func testKnownColorsResolveDistinctlyFromFallback() {
        // Every advertised star color must map to a real color, not the fallback.
        let sentinel = Color.black
        for name in AppColors.starColors {
            XCTAssertNotEqual(
                AppColors.color(named: name, default: sentinel),
                sentinel,
                "\(name) should resolve to a concrete color"
            )
        }
    }

    func testUnknownColorReturnsFallback() {
        XCTAssertEqual(AppColors.color(named: "not-a-color", default: .black), .black)
    }

    func testUnknownColorDefaultFallbackIsYellow() {
        XCTAssertEqual(AppColors.color(named: "not-a-color"), .yellow)
    }

    // MARK: - Hex colors

    func testHexParsesWithAndWithoutHash() throws {
        let withHash = try XCTUnwrap(AppColors.rgb(hex: "#FF8000"))
        let withoutHash = try XCTUnwrap(AppColors.rgb(hex: "ff8000"))
        XCTAssertEqual(withHash.red, 1, accuracy: 0.001)
        XCTAssertEqual(withHash.green, 128.0 / 255, accuracy: 0.001)
        XCTAssertEqual(withHash.blue, 0, accuracy: 0.001)
        XCTAssertEqual(withoutHash.green, withHash.green, accuracy: 0.001)
    }

    func testInvalidHexIsRejected() {
        XCTAssertNil(AppColors.rgb(hex: "#FFF"))
        XCTAssertNil(AppColors.rgb(hex: "#GGGGGG"))
        XCTAssertNil(AppColors.rgb(hex: ""))
    }

    func testInvalidHexColorReturnsFallback() {
        XCTAssertEqual(AppColors.color(hex: "nope", default: .black), .black)
    }

    // MARK: - Hex from a color

    func testHexFromColor() {
        XCTAssertEqual(AppColors.hex(from: NSColor(srgbRed: 1, green: 0.5, blue: 0, alpha: 1)), "#FF8000")
        XCTAssertEqual(AppColors.hex(from: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)), "#000000")
    }

    func testHexFromColorInAnotherColorSpaceIsConverted() {
        XCTAssertEqual(AppColors.hex(from: NSColor(white: 1, alpha: 1)), "#FFFFFF")
    }

    func testHexFromPatternColorIsNil() {
        XCTAssertNil(AppColors.hex(from: NSColor(patternImage: NSImage(size: NSSize(width: 1, height: 1)))))
    }

    func testHexRoundTripsThroughAColor() {
        XCTAssertEqual(AppColors.hex(from: NSColor(AppColors.color(hex: "#102A43"))), "#102A43")
    }

    func testNormalizedHexUppercasesAndAddsTheHash() {
        XCTAssertEqual(AppColors.normalizedHex("1e1e24"), "#1E1E24")
        XCTAssertEqual(AppColors.normalizedHex("#1e1E24"), "#1E1E24")
    }

    func testNormalizedHexRejectsInvalidColors() {
        XCTAssertNil(AppColors.normalizedHex("#12345"))
        XCTAssertNil(AppColors.normalizedHex("blue"))
    }

    func testDarkAndLightColorsAreToldApart() {
        XCTAssertTrue(AppColors.isDark(hex: "#000000"))
        XCTAssertTrue(AppColors.isDark(hex: "#102A43"))
        XCTAssertFalse(AppColors.isDark(hex: "#FFFFFF"))
        XCTAssertFalse(AppColors.isDark(hex: "#FFD166"))
    }

    func testInvalidColorCountsAsDark() {
        XCTAssertTrue(AppColors.isDark(hex: "nope"))
    }

    func testSwatchImageHasTheAskedSize() {
        let image = AppColors.swatchImage(hex: "#102A43", diameter: 20)
        XCTAssertEqual(image.size, NSSize(width: 20, height: 20))
        XCTAssertFalse(image.isTemplate)
    }
}
