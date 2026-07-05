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

    func testIsGeneratedOutputDetectsOptimizedSibling() {
        let url = URL(fileURLWithPath: "/tmp/photo-optimized.jpg")
        XCTAssertTrue(OutputPathBuilder.isGeneratedOutput(for: url))
    }

    func testIsGeneratedOutputDetectsOptimizingTempFile() {
        let url = URL(fileURLWithPath: "/tmp/photo.optimizing.jpg")
        XCTAssertTrue(OutputPathBuilder.isGeneratedOutput(for: url))
    }

    func testIsGeneratedOutputDetectsBackupOriginal() {
        let url = URL(fileURLWithPath: "/tmp/photo.backup-original")
        XCTAssertTrue(OutputPathBuilder.isGeneratedOutput(for: url))
    }

    func testIsGeneratedOutputIgnoresOriginalFile() {
        let url = URL(fileURLWithPath: "/tmp/photo.jpg")
        XCTAssertFalse(OutputPathBuilder.isGeneratedOutput(for: url))
    }
}
