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
}
