import SwiftUI

struct PipelinesSettingsPane: View {
    @Binding var processingPipelines: [ProcessingPipeline]
    @Binding var shelfLayoutPreset: ShelfLayoutPreset
    @Binding var shelfProcessSlots: [ShelfProcessSlot]
    @State private var selectedPipelineID: UUID?

    var body: some View {
        Form {
            Section {
                Text("Define image preprocessing pipelines that run before optimization. Assign them to shelf drop zones below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if processingPipelines.isEmpty {
                    Text("No pipelines yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach($processingPipelines) { $pipeline in
                        pipelineRow(pipeline: $pipeline)
                    }
                    .onDelete(perform: deletePipelines)
                }

                Button("Add pipeline") {
                    addPipeline()
                }
            } header: {
                Label("Custom pipelines", systemImage: "arrow.triangle.branch")
            }

            if let selectedIndex = selectedPipelineIndex {
                pipelineEditorSection(pipeline: $processingPipelines[selectedIndex])
            }

            Section {
                Picker("Shelf layout", selection: $shelfLayoutPreset) {
                    ForEach(ShelfLayoutPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }

                Text("Choose how the shelf splits into drop zones. Each zone can run standard optimization or a custom pipeline.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach($shelfProcessSlots) { $slot in
                    shelfSlotRow(slot: $slot)
                }
            } header: {
                Label("Shelf layout", systemImage: "rectangle.split.2x1")
            }
        }
        .formStyle(.grouped)
        .padding(24)
    }

    private var selectedPipelineIndex: Int? {
        guard let selectedPipelineID else { return nil }
        return processingPipelines.firstIndex(where: { $0.id == selectedPipelineID })
    }

    private var enabledPipelines: [ProcessingPipeline] {
        processingPipelines.filter(\.isEnabled)
    }

    @ViewBuilder
    private func pipelineRow(pipeline: Binding<ProcessingPipeline>) -> some View {
        HStack(spacing: 8) {
            Toggle(isOn: pipeline.isEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pipeline.wrappedValue.name)
                        .font(.body.weight(.medium))
                    Text(pipelineSummary(pipeline.wrappedValue))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            Spacer(minLength: 8)

            Button {
                selectedPipelineID = pipeline.wrappedValue.id
            } label: {
                Image(systemName: selectedPipelineID == pipeline.wrappedValue.id ? "pencil.circle.fill" : "pencil.circle")
            }
            .buttonStyle(.plain)
            .help("Edit pipeline")
        }
    }

    @ViewBuilder
    private func pipelineEditorSection(pipeline: Binding<ProcessingPipeline>) -> some View {
        Section {
            TextField("Name", text: pipeline.name)

            Toggle("Convert to JPEG", isOn: convertToJPEGBinding(for: pipeline))

            Toggle("Limit max dimension", isOn: resizeEnabledBinding(for: pipeline))

            if resizeEnabled(for: pipeline.wrappedValue) {
                Stepper(
                    "Max dimension: \(resizeDimension(for: pipeline.wrappedValue)) px",
                    value: resizeDimensionBinding(for: pipeline),
                    in: PipelineSettings.maxDimensionRange.lowerBound...PipelineSettings.maxDimensionRange.upperBound,
                    step: 64
                )
            }

            Text("Pipeline steps run before the normal optimizer using the selected quality preset.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Label("Edit pipeline", systemImage: "slider.horizontal.below.rectangle")
        }
    }

    @ViewBuilder
    private func shelfSlotRow(slot: Binding<ShelfProcessSlot>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Zone label", text: slot.label)

            Picker("Process", selection: slotAssignmentBinding(for: slot)) {
                Text("Standard optimization").tag(ProcessAssignment.standard)
                ForEach(enabledPipelines) { pipeline in
                    Text(pipeline.name).tag(ProcessAssignment.pipeline(pipeline.id))
                }
            }

            LabeledContent("Share of shelf") {
                Text("\(slot.wrappedValue.weight)")
            }
        }
        .padding(.vertical, 4)
    }

    private func pipelineSummary(_ pipeline: ProcessingPipeline) -> String {
        if pipeline.steps.isEmpty {
            return "No steps"
        }
        return pipeline.steps.map(\.displayName).joined(separator: " → ")
    }

    private func addPipeline() {
        let pipeline = ProcessingPipeline(
            name: "New pipeline",
            mediaKind: .image,
            steps: [
                .convertImageFormat(.jpeg),
                .resizeImageMaxDimension(PipelineSettings.defaultMaxDimension)
            ]
        )
        processingPipelines.append(pipeline)
        selectedPipelineID = pipeline.id
    }

    private func deletePipelines(at offsets: IndexSet) {
        let removedIDs = offsets.map { processingPipelines[$0].id }
        processingPipelines.remove(atOffsets: offsets)
        if let selectedPipelineID, removedIDs.contains(selectedPipelineID) {
            self.selectedPipelineID = processingPipelines.first?.id
        }
        shelfProcessSlots = PipelineSettings.normalizeSlots(
            shelfProcessSlots,
            layout: shelfLayoutPreset,
            pipelines: processingPipelines
        )
    }

    private func slotAssignmentBinding(for slot: Binding<ShelfProcessSlot>) -> Binding<ProcessAssignment> {
        Binding(
            get: { slot.wrappedValue.assignment },
            set: { newValue in
                slot.wrappedValue.assignment = newValue
                shelfProcessSlots = PipelineSettings.normalizeSlots(
                    shelfProcessSlots,
                    layout: shelfLayoutPreset,
                    pipelines: processingPipelines
                )
            }
        )
    }

    private func convertToJPEGBinding(for pipeline: Binding<ProcessingPipeline>) -> Binding<Bool> {
        Binding(
            get: { pipeline.wrappedValue.steps.contains(where: {
                if case .convertImageFormat = $0 { return true }
                return false
            }) },
            set: { enabled in
                var steps = pipeline.wrappedValue.steps.filter {
                    if case .convertImageFormat = $0 { return false }
                    return true
                }
                if enabled {
                    steps.insert(.convertImageFormat(.jpeg), at: 0)
                }
                pipeline.wrappedValue.steps = steps
            }
        )
    }

    private func resizeEnabled(for pipeline: ProcessingPipeline) -> Bool {
        pipeline.steps.contains {
            if case .resizeImageMaxDimension = $0 { return true }
            return false
        }
    }

    private func resizeEnabledBinding(for pipeline: Binding<ProcessingPipeline>) -> Binding<Bool> {
        Binding(
            get: { resizeEnabled(for: pipeline.wrappedValue) },
            set: { enabled in
                var steps = pipeline.wrappedValue.steps.filter {
                    if case .resizeImageMaxDimension = $0 { return false }
                    return true
                }
                if enabled {
                    steps.append(.resizeImageMaxDimension(PipelineSettings.defaultMaxDimension))
                }
                pipeline.wrappedValue.steps = steps
            }
        )
    }

    private func resizeDimension(for pipeline: ProcessingPipeline) -> Int {
        for step in pipeline.steps {
            if case let .resizeImageMaxDimension(value) = step {
                return value
            }
        }
        return PipelineSettings.defaultMaxDimension
    }

    private func resizeDimensionBinding(for pipeline: Binding<ProcessingPipeline>) -> Binding<Int> {
        Binding(
            get: { resizeDimension(for: pipeline.wrappedValue) },
            set: { newValue in
                let clamped = PipelineSettings.clampedMaxDimension(newValue)
                var steps = pipeline.wrappedValue.steps
                var replaced = false
                for index in steps.indices {
                    if case .resizeImageMaxDimension = steps[index] {
                        steps[index] = .resizeImageMaxDimension(clamped)
                        replaced = true
                    }
                }
                if !replaced {
                    steps.append(.resizeImageMaxDimension(clamped))
                }
                pipeline.wrappedValue.steps = steps
            }
        )
    }
}
