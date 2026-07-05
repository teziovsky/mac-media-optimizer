import XCTest
@testable import MacMediaOptimizer

final class CompressionPresetTests: XCTestCase {
    func testDefaultPresetIsVisuallyLossless() {
        XCTAssertEqual(CompressionPreset.visuallyLossless.rawValue, 0)
        XCTAssertEqual(CompressionPreset.visuallyLossless.jpegQuality, 94)
        XCTAssertNil(CompressionPreset.visuallyLossless.pngPaletteColors)
        XCTAssertEqual(CompressionPreset.visuallyLossless.gifLossyLevel, 0)
    }

    func testGifsicleArguments() {
        XCTAssertEqual(CompressionPreset.visuallyLossless.gifsicleArguments(), ["-O3"])
        XCTAssertEqual(
            CompressionPreset.balanced.gifsicleArguments(),
            ["-O3", "--lossy=30"]
        )
    }

    func testGhostscriptIncludesResolution() {
        let args = CompressionPreset.smallest.ghostscriptArguments(
            inputPath: "/in.pdf",
            outputPath: "/out.pdf"
        )
        XCTAssertTrue(args.contains("-dColorImageResolution=150"))
        XCTAssertTrue(args.contains("/in.pdf"))
        XCTAssertTrue(args.contains("-sOutputFile=/out.pdf"))
    }

    func testVipsJPEGOptions() {
        XCTAssertEqual(
            CompressionPreset.balanced.vipsJPEGOptionsString(),
            "Q=85,optimize_coding,trellis_quant,overshoot_deringing,interlace,optimize_scans,quant_table=3"
        )
    }
}
