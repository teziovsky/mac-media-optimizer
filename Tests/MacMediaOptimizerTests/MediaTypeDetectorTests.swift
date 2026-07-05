import XCTest

@testable import MacMediaOptimizer

final class MediaTypeDetectorTests: XCTestCase {
    func testImageExtensions() {
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.png")), .image)
        XCTAssertEqual(
            MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.JPEG")), .image)
        XCTAssertEqual(
            MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.heic")), .image)
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.bmp")), .image)
    }

    func testVideoExtensions() {
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.mp4")), .video)
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.mov")), .video)
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.mkv")), .video)
        XCTAssertTrue(MediaTypeDetector.isSupported(URL(fileURLWithPath: "/tmp/a.MKV")))
    }

    func testPDFAndGIF() {
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.pdf")), .pdf)
        XCTAssertEqual(MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.gif")), .gif)
    }

    func testUnsupported() {
        XCTAssertEqual(
            MediaTypeDetector.mediaKind(for: URL(fileURLWithPath: "/tmp/a.txt")), .unsupported)
        XCTAssertFalse(MediaTypeDetector.isSupported(URL(fileURLWithPath: "/tmp/a.txt")))
    }
}
