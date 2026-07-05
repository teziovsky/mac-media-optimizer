import XCTest
@testable import MacMediaOptimizer

final class ImageOptimizerTests: XCTestCase {
    func testVipsLoadPathAddsUnlimitedForHEIC() {
        let url = URL(fileURLWithPath: "/tmp/photo.heic")
        XCTAssertEqual(ImageOptimizer.vipsLoadPath(for: url), "/tmp/photo.heic[unlimited]")
    }

    func testVipsLoadPathAddsUnlimitedForHEIF() {
        let url = URL(fileURLWithPath: "/tmp/photo.heif")
        XCTAssertEqual(ImageOptimizer.vipsLoadPath(for: url), "/tmp/photo.heif[unlimited]")
    }

    func testVipsLoadPathLeavesOtherFormatsUnchanged() {
        let url = URL(fileURLWithPath: "/tmp/photo.jpg")
        XCTAssertEqual(ImageOptimizer.vipsLoadPath(for: url), "/tmp/photo.jpg")
    }
}
