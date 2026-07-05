import XCTest
@testable import MacMediaOptimizer

final class ProcessingPipelineTests: XCTestCase {
    func testPipelineRoundTripEncoding() throws {
        let pipeline = ProcessingPipeline(
            name: "JPG 2K",
            mediaKind: .image,
            steps: [
                .convertImageFormat(.jpeg),
                .resizeImageMaxDimension(2048)
            ],
            isEnabled: true
        )

        let data = try JSONEncoder().encode([pipeline])
        let decoded = try JSONDecoder().decode([ProcessingPipeline].self, from: data)

        XCTAssertEqual(decoded, [pipeline])
    }

    func testProcessAssignmentRoundTripEncoding() throws {
        let assignments: [ProcessAssignment] = [
            .standard,
            .pipeline(UUID(uuidString: "A1B2C3D4-E5F6-7890-ABCD-EF1234567890")!)
        ]

        let data = try JSONEncoder().encode(assignments)
        let decoded = try JSONDecoder().decode([ProcessAssignment].self, from: data)

        XCTAssertEqual(decoded, assignments)
    }

    func testDefaultPipelinesIncludeJPG2KTemplate() {
        let pipelines = PipelineSettings.defaultPipelines()

        XCTAssertEqual(pipelines.count, 1)
        XCTAssertEqual(pipelines.first?.name, "JPG 2K")
        XCTAssertFalse(pipelines.first?.isEnabled ?? true)
        XCTAssertEqual(pipelines.first?.steps.count, 2)
    }

    func testClampedMaxDimension() {
        XCTAssertEqual(PipelineSettings.clampedMaxDimension(100), 256)
        XCTAssertEqual(PipelineSettings.clampedMaxDimension(2048), 2048)
        XCTAssertEqual(PipelineSettings.clampedMaxDimension(99999), 8192)
    }
}
