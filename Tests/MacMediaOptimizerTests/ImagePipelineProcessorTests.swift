import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import MacMediaOptimizer

final class ImagePipelineProcessorTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImagePipelineProcessorTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    func testResizeDoesNotUpscaleBelowMaxDimension() throws {
        let image = makeSolidImage(width: 800, height: 600)
        let resized = try ImagePipelineProcessor.resize(image: image, maxDimension: 2048)

        XCTAssertEqual(resized.width, 800)
        XCTAssertEqual(resized.height, 600)
    }

    func testResizePreservesAspectRatioAboveMaxDimension() throws {
        let image = makeSolidImage(width: 4000, height: 2000)
        let resized = try ImagePipelineProcessor.resize(image: image, maxDimension: 2048)

        XCTAssertEqual(resized.width, 2048)
        XCTAssertEqual(resized.height, 1024)
    }

    func testJPEGConversionChangesExtension() throws {
        let inputURL = tempDirectory.appendingPathComponent("input.png")
        try writePNG(at: inputURL, width: 1200, height: 800)

        let pipeline = ProcessingPipeline(
            name: "JPG",
            mediaKind: .image,
            steps: [.convertImageFormat(.jpeg)],
            isEnabled: true
        )

        let result = try ImagePipelineProcessor.process(
            inputURL: inputURL,
            pipeline: pipeline,
            preset: .balanced
        )
        defer {
            for url in result.cleanupURLs {
                try? FileManager.default.removeItem(at: url)
            }
        }

        XCTAssertTrue(result.didTransform)
        XCTAssertEqual(result.outputExtension, "jpg")
        XCTAssertEqual(result.processedURL.pathExtension.lowercased(), "jpg")
    }

    func testPipelineDoesNotTransformWhenAlreadyWithinLimits() throws {
        let inputURL = tempDirectory.appendingPathComponent("input.jpg")
        try writeJPEG(at: inputURL, width: 800, height: 600)

        let pipeline = ProcessingPipeline(
            name: "JPG 2K",
            mediaKind: .image,
            steps: [
                .convertImageFormat(.jpeg),
                .resizeImageMaxDimension(2048)
            ],
            isEnabled: true
        )

        let result = try ImagePipelineProcessor.process(
            inputURL: inputURL,
            pipeline: pipeline,
            preset: .balanced
        )

        XCTAssertFalse(result.didTransform)
        XCTAssertEqual(result.processedURL, inputURL)
        XCTAssertTrue(result.cleanupURLs.isEmpty)
    }

    private func makeSolidImage(width: Int, height: Int) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(NSColor.red.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    private func writePNG(at url: URL, width: Int, height: Int) throws {
        let image = makeSolidImage(width: width, height: height)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            XCTFail("Could not create PNG destination")
            return
        }
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    private func writeJPEG(at url: URL, width: Int, height: Int) throws {
        let image = makeSolidImage(width: width, height: height)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            XCTFail("Could not create JPEG destination")
            return
        }
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
