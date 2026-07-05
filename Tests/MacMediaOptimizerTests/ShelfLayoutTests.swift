import XCTest
@testable import MacMediaOptimizer

final class ShelfLayoutTests: XCTestCase {
    func testTwoUnevenStandardLargeWeights() {
        let preset = ShelfLayoutPreset.twoUnevenStandardLarge

        XCTAssertEqual(preset.slotCount, 2)
        XCTAssertEqual(preset.defaultWeights, [2, 1])
    }

    func testTwoUnevenCustomLargeWeights() {
        let preset = ShelfLayoutPreset.twoUnevenCustomLarge

        XCTAssertEqual(preset.defaultWeights, [1, 2])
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
            ShelfProcessSlot(label: "Custom", assignment: .pipeline(pipelineID), weight: 1)
        ]

        let normalized = PipelineSettings.normalizeSlots(
            slots,
            layout: .twoUnevenStandardLarge,
            pipelines: pipelines
        )

        XCTAssertEqual(normalized.count, 2)
        XCTAssertEqual(normalized[1].assignment, .standard)
        XCTAssertEqual(normalized[0].weight, 2)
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
    }
}
