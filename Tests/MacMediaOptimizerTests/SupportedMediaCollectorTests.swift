import XCTest
@testable import MacMediaOptimizer

final class SupportedMediaCollectorTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    func testSupportedFilesSkipsGeneratedOutputs() throws {
        let original = tempDirectory.appendingPathComponent("photo.jpg")
        let optimized = tempDirectory.appendingPathComponent("photo-optimized.jpg")
        try Data([0x01]).write(to: original)
        try Data([0x02]).write(to: optimized)

        let files = SupportedMediaCollector.supportedFiles(in: tempDirectory)

        XCTAssertEqual(files.count, 1)
        XCTAssertEqual(files[0].lastPathComponent, original.lastPathComponent)
    }

    func testSupportedFilesFindsNestedSupportedFiles() throws {
        let nested = tempDirectory.appendingPathComponent("nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        let nestedFile = nested.appendingPathComponent("clip.mov")
        try Data([0x01]).write(to: nestedFile)

        let files = SupportedMediaCollector.supportedFiles(in: tempDirectory)

        XCTAssertEqual(files.count, 1)
        XCTAssertEqual(files[0].lastPathComponent, nestedFile.lastPathComponent)
    }

    func testExpandedDropURLsExpandsDirectory() throws {
        let nested = tempDirectory.appendingPathComponent("nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        let nestedFile = nested.appendingPathComponent("clip.mov")
        try Data([0x01]).write(to: nestedFile)

        let expanded = SupportedMediaCollector.expandedDropURLs(from: [tempDirectory])

        XCTAssertEqual(expanded.count, 1)
        XCTAssertEqual(expanded[0].lastPathComponent, nestedFile.lastPathComponent)
    }

    func testExpandedDropURLsKeepsSingleSupportedFile() throws {
        let file = tempDirectory.appendingPathComponent("photo.jpg")
        try Data([0x01]).write(to: file)

        let expanded = SupportedMediaCollector.expandedDropURLs(from: [file])

        XCTAssertEqual(expanded.count, 1)
        XCTAssertEqual(expanded[0].lastPathComponent, file.lastPathComponent)
    }
}
