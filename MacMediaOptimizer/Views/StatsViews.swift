import SwiftUI

struct StatsHeaderView: View {
    let summary: StatsSummary

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(AppBranding.appName)
                    .font(.system(size: 28, weight: .bold))
                Text("Lifetime space saved: \(ByteCountFormatting.string(for: summary.totalBytesSaved))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(FileCountFormatting.filesProcessed(summary.totalFilesProcessed))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            kindBreakdown
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 16, interactive: false)
    }

    private var kindBreakdown: some View {
        VStack(alignment: .trailing, spacing: 4) {
            ForEach(SupportedMediaKind.statsKinds, id: \.self) { kind in
                let stats = summary.stats(for: kind)
                if stats.fileCount > 0 {
                    Text("\(kind.statsDisplayName): \(stats.fileCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct SettingsStatsView: View {
    let summary: StatsSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            summaryRows

            if hasKindStats {
                Divider()
                kindBreakdown
            }

            if !summary.monthly.isEmpty {
                Divider()
                monthlyBreakdown
            }
        }
    }

    private var summaryRows: some View {
        VStack(spacing: 8) {
            LabeledContent("Files processed") {
                Text("\(summary.totalFilesProcessed)")
                    .foregroundStyle(.secondary)
            }
            LabeledContent("Space saved") {
                Text(ByteCountFormatting.string(for: summary.totalBytesSaved))
                    .foregroundStyle(.green)
            }
        }
    }

    private var hasKindStats: Bool {
        SupportedMediaKind.statsKinds.contains { summary.stats(for: $0).fileCount > 0 }
    }

    private var kindBreakdown: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("By type")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(SupportedMediaKind.statsKinds, id: \.self) { kind in
                let stats = summary.stats(for: kind)
                if stats.fileCount > 0 {
                    HStack {
                        Text(kind.statsDisplayName)
                        Spacer()
                        Text(FileCountFormatting.files(stats.fileCount))
                            .foregroundStyle(.secondary)
                        Text(ByteCountFormatting.string(for: stats.bytesSaved))
                            .foregroundStyle(.green)
                            .frame(minWidth: 64, alignment: .trailing)
                    }
                    .font(.caption)
                }
            }
        }
    }

    private var monthlyBreakdown: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By month")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(summary.monthly.prefix(12)) { month in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(month.displayLabel)
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text(FileCountFormatting.files(month.fileCount))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(ByteCountFormatting.string(for: month.bytesSaved))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.green)
                    }

                    HStack(spacing: 8) {
                        ForEach(SupportedMediaKind.statsKinds, id: \.self) { kind in
                            if let count = month.byKind[kind], count > 0 {
                                Text("\(kind.statsDisplayName) \(count)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct DetailedStatsView: View {
    let summary: StatsSummary

    var body: some View {
        SettingsStatsView(summary: summary)
    }
}

struct MenuBarStatsSection: View {
    let summary: StatsSummary

    var body: some View {
        Section("Statistics") {
            Text(FileCountFormatting.filesProcessed(summary.totalFilesProcessed))
            Text("\(ByteCountFormatting.string(for: summary.totalBytesSaved)) saved")

            ForEach(SupportedMediaKind.statsKinds, id: \.self) { kind in
                let stats = summary.stats(for: kind)
                if stats.fileCount > 0 {
                    Text("\(kind.statsDisplayName): \(stats.fileCount)")
                }
            }
        }
    }
}
