import XCTest
@testable import MacMediaOptimizer

final class OutputPathBuilderTests: XCTestCase {
    func testOptimizedSiblingURL() {
        let input = URL(fileURLWithPath: "/tmp/photo.jpg")
        let output = OutputPathBuilder.optimizedSiblingURL(for: input)
        XCTAssertEqual(output.lastPathComponent, "photo-optimized.jpg")
    }

    func testCopyWithSuffixMode() {
        let input = URL(fileURLWithPath: "/tmp/clip.mov")
        let output = OutputPathBuilder.outputURL(for: input, saveMode: .copyWithSuffix)
        XCTAssertEqual(output.lastPathComponent, "clip-optimized.mov")
    }

    func testReplaceInPlaceUsesTempName() {
        let input = URL(fileURLWithPath: "/tmp/doc.pdf")
        let output = OutputPathBuilder.outputURL(for: input, saveMode: .replaceInPlace)
        XCTAssertTrue(output.lastPathComponent.contains(".optimizing"))
        XCTAssertEqual(OutputPathBuilder.finalURL(afterWriting: output, inputURL: input, saveMode: .replaceInPlace), input)
    }
}
