import XCTest

@testable import MacMediaOptimizer

final class ShelfLayoutTests: XCTestCase {
    func testAvailableLayoutPresets() {
        XCTAssertEqual(ShelfLayoutPreset.allCases, [.oneSlot, .twoEqual, .fourEqual])
    }

    func testShelfContentSizeExpandsForMultiZoneLayouts() {
        let single = ShelfTileLayout.shelfContentSize(for: 1)
        let two = ShelfTileLayout.shelfContentSize(for: 2)
        let four = ShelfTileLayout.shelfContentSize(for: 4)

        XCTAssertEqual(single.width, ShelfTileLayout.width)
        XCTAssertGreaterThan(two.width, single.width)
        XCTAssertEqual(two.height, single.height)
        XCTAssertEqual(four.width, two.width)
        XCTAssertEqual(four.height, single.height)
    }

    func testNormalizeSlotsFallsBackWhenPipelineDisabled() {
        let pipelineID = UUID()
        let pipelines = [
            ProcessingPipeline(
                id: pipelineID,
                name: "Disabled",
                mediaKind: .image,
                steps: [.convertImageFormat(.jpeg)],
                isEnabled: false
            )
        ]

        let slots = [
            ShelfProcessSlot(label: "Standard", assignment: .standard, weight: 2),
            ShelfProcessSlot(label: "Custom", assignment: .pipeline(pipelineID), weight: 1),
        ]

        let normalized = PipelineSettings.normalizeSlots(
            slots,
            layout: .twoEqual,
            pipelines: pipelines
        )

        XCTAssertEqual(normalized.count, 2)
        XCTAssertEqual(normalized[1].assignment, .standard)
        XCTAssertEqual(normalized[0].weight, 1)
        XCTAssertEqual(normalized[1].weight, 1)
    }

    func testNormalizeSlotsResizesForFourEqualLayout() {
        let slots = [
            ShelfProcessSlot(label: "Only", assignment: .standard, weight: 1)
        ]

        let normalized = PipelineSettings.normalizeSlots(
            slots,
            layout: .fourEqual,
            pipelines: []
        )

        XCTAssertEqual(normalized.count, 4)
        XCTAssertEqual(normalized.map(\.weight), [1, 1, 1, 1])
        XCTAssertEqual(normalized.map(\.label), ["Only", "Custom 1", "Custom 2", "Custom 3"])
    }
}
