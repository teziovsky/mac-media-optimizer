import AppKit
import XCTest
@testable import MacMediaOptimizer

final class DragShelfMonitorTests: XCTestCase {
    private let testPasteboardName = NSPasteboard.Name("MacMediaOptimizerTests.Drag")

    override func tearDown() {
        NSPasteboard(name: testPasteboardName).clearContents()
        super.tearDown()
    }

    func testEmptyPasteboardIsNotFileDrag() {
        let pasteboard = NSPasteboard(name: testPasteboardName)
        pasteboard.clearContents()

        XCTAssertFalse(DragPasteboardValidator.hasSupportedFilePayload(on: pasteboard))
    }

    func testTypeOnlyPasteboardIsNotFileDrag() {
        let pasteboard = NSPasteboard(name: testPasteboardName)
        pasteboard.clearContents()
        pasteboard.setString("", forType: .fileURL)

        XCTAssertFalse(DragPasteboardValidator.hasSupportedFilePayload(on: pasteboard))
    }

    func testFilenamesPasteboardIsFileDrag() {
        let pasteboard = NSPasteboard(name: testPasteboardName)
        pasteboard.clearContents()
        pasteboard.setPropertyList(["/Users/test/Picture.jpg"], forType: NSPasteboard.PasteboardType("NSFilenamesPboardType"))

        XCTAssertTrue(DragPasteboardValidator.hasSupportedFilePayload(on: pasteboard))
    }

    func testFileURLPasteboardIsFileDrag() {
        let pasteboard = NSPasteboard(name: testPasteboardName)
        pasteboard.clearContents()
        pasteboard.setString("file:///Users/test/Picture.jpg", forType: .fileURL)

        XCTAssertTrue(DragPasteboardValidator.hasSupportedFilePayload(on: pasteboard))
    }
}
