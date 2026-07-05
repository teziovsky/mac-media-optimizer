import XCTest
@testable import MacMediaOptimizer

final class PathDisplayFormattingTests: XCTestCase {
    private let home = "/Users/kuba"

    func testHomeDirectoryRendersAsTilde() {
        XCTAssertEqual(
            PathDisplayFormatting.displayPath(for: home, homeDirectory: home),
            "~"
        )
    }

    func testPathInsideHomeRendersWithTildePrefix() {
        XCTAssertEqual(
            PathDisplayFormatting.displayPath(for: "/Users/kuba/Pictures", homeDirectory: home),
            "~/Pictures"
        )
    }

    func testSimilarPrefixDoesNotReplace() {
        XCTAssertEqual(
            PathDisplayFormatting.displayPath(for: "/Users/kuba-other/Pictures", homeDirectory: home),
            "/Users/kuba-other/Pictures"
        )
    }

    func testUnrelatedPathIsUnchanged() {
        XCTAssertEqual(
            PathDisplayFormatting.displayPath(for: "/tmp/file.png", homeDirectory: home),
            "/tmp/file.png"
        )
    }
}

final class ShelfModifierKeyTests: XCTestCase {
    func testNoneIsAlwaysSatisfied() {
        XCTAssertTrue(ShelfModifierKey.none.isPressed(in: []))
        XCTAssertTrue(ShelfModifierKey.none.isPressed(in: [.shift, .command]))
    }

    func testShiftRequiresShiftFlag() {
        XCTAssertTrue(ShelfModifierKey.shift.isPressed(in: [.shift]))
        XCTAssertFalse(ShelfModifierKey.shift.isPressed(in: []))
    }
}
