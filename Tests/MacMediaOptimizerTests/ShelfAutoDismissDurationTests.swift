import XCTest
@testable import MacMediaOptimizer

final class ShelfAutoDismissDurationTests: XCTestCase {
    func testNormalizedMapsInvalidValuesToDefault() {
        XCTAssertEqual(ShelfAutoDismissDuration.normalized(seconds: 0), .fifteen)
        XCTAssertEqual(ShelfAutoDismissDuration.normalized(seconds: 7), .fifteen)
        XCTAssertEqual(ShelfAutoDismissDuration.normalized(seconds: 60), .fifteen)
    }

    func testNormalizedPreservesAllowedValues() {
        XCTAssertEqual(ShelfAutoDismissDuration.normalized(seconds: 3), .three)
        XCTAssertEqual(ShelfAutoDismissDuration.normalized(seconds: 30), .thirty)
    }
}
