import Foundation

enum ImageOutputFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case jpeg

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .jpeg: return "JPEG"
        }
    }

    var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        }
    }
}

enum PipelineStep: Codable, Equatable, Sendable {
    case convertImageFormat(ImageOutputFormat)
    case resizeImageMaxDimension(Int)

    private enum CodingKeys: String, CodingKey {
        case type
        case format
        case maxDimension
    }

    private enum StepType: String, Codable {
        case convertImageFormat
        case resizeImageMaxDimension
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(StepType.self, forKey: .type)
        switch type {
        case .convertImageFormat:
            let format = try container.decode(ImageOutputFormat.self, forKey: .format)
            self = .convertImageFormat(format)
        case .resizeImageMaxDimension:
            let maxDimension = try container.decode(Int.self, forKey: .maxDimension)
            self = .resizeImageMaxDimension(maxDimension)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .convertImageFormat(format):
            try container.encode(StepType.convertImageFormat, forKey: .type)
            try container.encode(format, forKey: .format)
        case let .resizeImageMaxDimension(maxDimension):
            try container.encode(StepType.resizeImageMaxDimension, forKey: .type)
            try container.encode(maxDimension, forKey: .maxDimension)
        }
    }

    var displayName: String {
        switch self {
        case let .convertImageFormat(format):
            return "Convert to \(format.displayName)"
        case let .resizeImageMaxDimension(maxDimension):
            return "Max dimension \(maxDimension) px"
        }
    }
}

struct ProcessingPipeline: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var name: String
    var mediaKind: SupportedMediaKind
    var steps: [PipelineStep]
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        name: String,
        mediaKind: SupportedMediaKind = .image,
        steps: [PipelineStep] = [],
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.mediaKind = mediaKind
        self.steps = steps
        self.isEnabled = isEnabled
    }

    static func jpg2KTemplate(id: UUID = UUID()) -> ProcessingPipeline {
        ProcessingPipeline(
            id: id,
            name: "JPG 2K",
            mediaKind: .image,
            steps: [
                .convertImageFormat(.jpeg),
                .resizeImageMaxDimension(2048)
            ],
            isEnabled: false
        )
    }
}

enum ProcessAssignment: Codable, Equatable, Hashable, Sendable {
    case standard
    case pipeline(UUID)

    private enum CodingKeys: String, CodingKey {
        case type
        case pipelineID
    }

    private enum AssignmentType: String, Codable {
        case standard
        case pipeline
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(AssignmentType.self, forKey: .type)
        switch type {
        case .standard:
            self = .standard
        case .pipeline:
            let pipelineID = try container.decode(UUID.self, forKey: .pipelineID)
            self = .pipeline(pipelineID)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .standard:
            try container.encode(AssignmentType.standard, forKey: .type)
        case let .pipeline(pipelineID):
            try container.encode(AssignmentType.pipeline, forKey: .type)
            try container.encode(pipelineID, forKey: .pipelineID)
        }
    }

    func displayName(pipelines: [ProcessingPipeline]) -> String {
        switch self {
        case .standard:
            return "Standard optimization"
        case let .pipeline(id):
            return pipelines.first(where: { $0.id == id })?.name ?? "Unknown pipeline"
        }
    }
}

struct ShelfProcessSlot: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var label: String
    var assignment: ProcessAssignment
    var weight: Int

    init(
        id: UUID = UUID(),
        label: String,
        assignment: ProcessAssignment = .standard,
        weight: Int = 1
    ) {
        self.id = id
        self.label = label
        self.assignment = assignment
        self.weight = max(1, weight)
    }
}

enum ShelfLayoutPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case oneSlot
    case twoEqual
    case threeEqual
    case fourEqual
    case twoUnevenStandardLarge
    case twoUnevenCustomLarge

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .oneSlot: return "Single zone"
        case .twoEqual: return "Two equal zones"
        case .threeEqual: return "Three equal zones"
        case .fourEqual: return "Four equal zones"
        case .twoUnevenStandardLarge: return "Two zones (standard larger)"
        case .twoUnevenCustomLarge: return "Two zones (custom larger)"
        }
    }

    var slotCount: Int {
        switch self {
        case .oneSlot: return 1
        case .twoEqual, .twoUnevenStandardLarge, .twoUnevenCustomLarge: return 2
        case .threeEqual: return 3
        case .fourEqual: return 4
        }
    }

    var defaultWeights: [Int] {
        switch self {
        case .oneSlot: return [1]
        case .twoEqual: return [1, 1]
        case .threeEqual: return [1, 1, 1]
        case .fourEqual: return [1, 1, 1, 1]
        case .twoUnevenStandardLarge: return [2, 1]
        case .twoUnevenCustomLarge: return [1, 2]
        }
    }

    var defaultLabels: [String] {
        switch self {
        case .oneSlot:
            return ["Optimize"]
        case .twoEqual:
            return ["Standard", "Custom"]
        case .threeEqual:
            return ["Standard", "Custom 1", "Custom 2"]
        case .fourEqual:
            return ["Standard", "Custom 1", "Custom 2", "Custom 3"]
        case .twoUnevenStandardLarge:
            return ["Standard", "Custom"]
        case .twoUnevenCustomLarge:
            return ["Custom", "Standard"]
        }
    }

    var defaultAssignments: [ProcessAssignment] {
        switch self {
        case .oneSlot:
            return [.standard]
        case .twoEqual:
            return [.standard, .standard]
        case .threeEqual:
            return [.standard, .standard, .standard]
        case .fourEqual:
            return [.standard, .standard, .standard, .standard]
        case .twoUnevenStandardLarge:
            return [.standard, .standard]
        case .twoUnevenCustomLarge:
            return [.standard, .standard]
        }
    }

    func makeDefaultSlots(defaultPipelineID: UUID?) -> [ShelfProcessSlot] {
        let weights = defaultWeights
        let labels = defaultLabels
        var assignments = defaultAssignments

        if let pipelineID = defaultPipelineID {
            switch self {
            case .oneSlot:
                break
            case .twoEqual, .threeEqual, .fourEqual:
                if assignments.indices.contains(1) {
                    assignments[1] = .pipeline(pipelineID)
                }
            case .twoUnevenStandardLarge:
                if assignments.indices.contains(1) {
                    assignments[1] = .pipeline(pipelineID)
                }
            case .twoUnevenCustomLarge:
                if assignments.indices.contains(0) {
                    assignments[0] = .pipeline(pipelineID)
                }
            }
        }

        return zip(zip(labels, assignments), weights).map { pair, weight in
            ShelfProcessSlot(label: pair.0, assignment: pair.1, weight: weight)
        }
    }
}

enum PipelineSettings {
    static let maxDimensionRange = 256...8192
    static let defaultMaxDimension = 2048

    static func clampedMaxDimension(_ value: Int) -> Int {
        min(max(value, maxDimensionRange.lowerBound), maxDimensionRange.upperBound)
    }

    static func normalizeSlots(
        _ slots: [ShelfProcessSlot],
        layout: ShelfLayoutPreset,
        pipelines: [ProcessingPipeline]
    ) -> [ShelfProcessSlot] {
        let enabledPipelineIDs = Set(pipelines.filter(\.isEnabled).map(\.id))
        let weights = layout.defaultWeights

        var normalized: [ShelfProcessSlot] = []
        for index in 0..<layout.slotCount {
            let existing = slots.indices.contains(index) ? slots[index] : nil
            let weight = weights.indices.contains(index) ? weights[index] : 1
            let defaultLabel = layout.defaultLabels.indices.contains(index)
                ? layout.defaultLabels[index]
                : "Zone \(index + 1)"

            var assignment = existing?.assignment ?? layout.defaultAssignments[index]
            if case let .pipeline(id) = assignment {
                if !enabledPipelineIDs.contains(id) {
                    assignment = .standard
                }
            }

            let label = existing?.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? existing!.label
                : defaultLabel

            normalized.append(
                ShelfProcessSlot(
                    id: existing?.id ?? UUID(),
                    label: label,
                    assignment: assignment,
                    weight: weight
                )
            )
        }

        return normalized
    }

    static func defaultPipelines() -> [ProcessingPipeline] {
        [ProcessingPipeline.jpg2KTemplate()]
    }

    static func defaultLayout() -> ShelfLayoutPreset {
        .oneSlot
    }

    static func defaultSlots(pipelines: [ProcessingPipeline], layout: ShelfLayoutPreset) -> [ShelfProcessSlot] {
        let pipelineID = pipelines.first?.id
        return normalizeSlots(
            layout.makeDefaultSlots(defaultPipelineID: pipelineID),
            layout: layout,
            pipelines: pipelines
        )
    }
}
