import XCTest
@testable import MacMediaOptimizer

final class FileCountFormattingTests: XCTestCase {
    func testFilesSingular() {
        XCTAssertEqual(FileCountFormatting.files(1), "1 file")
    }

    func testFilesPlural() {
        XCTAssertEqual(FileCountFormatting.files(0), "0 files")
        XCTAssertEqual(FileCountFormatting.files(2), "2 files")
    }

    func testFilesProcessedSingular() {
        XCTAssertEqual(FileCountFormatting.filesProcessed(1), "1 file processed")
    }

    func testFilesProcessedPlural() {
        XCTAssertEqual(FileCountFormatting.filesProcessed(0), "0 files processed")
        XCTAssertEqual(FileCountFormatting.filesProcessed(5), "5 files processed")
    }
}
