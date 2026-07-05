import SwiftUI

struct StatsHeaderView: View {
    let summary: StatsSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(AppBranding.appName)
                .font(.system(size: 28, weight: .bold))

            StatsKPIGrid(summary: summary)

            if hasKindStats {
                StatsKindDistributionView(summary: summary)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 16, interactive: false)
    }

    private var hasKindStats: Bool {
        SupportedMediaKind.statsKinds.contains { summary.stats(for: $0).fileCount > 0 }
    }
}

struct StatsKPIGrid: View {
    let summary: StatsSummary

    var body: some View {
        HStack(spacing: 12) {
            StatsKPITile(
                title: "Files processed",
                value: "\(summary.totalFilesProcessed)",
                icon: "doc.fill",
                tint: .accentColor
            )
            StatsKPITile(
                title: "Space saved",
                value: ByteCountFormatting.string(for: summary.totalBytesSaved),
                icon: "arrow.down.circle.fill",
                tint: .green
            )
        }
    }
}

private struct StatsKPITile: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.headline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        }
    }
}

struct StatsKindDistributionView: View {
    let summary: StatsSummary

    private var segments: [(kind: SupportedMediaKind, count: Int)] {
        SupportedMediaKind.statsKinds.compactMap { kind in
            let count = summary.stats(for: kind).fileCount
            return count > 0 ? (kind, count) : nil
        }
    }

    private var totalCount: Int {
        segments.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("By type")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            if totalCount > 0 {
                GeometryReader { geometry in
                    HStack(spacing: 2) {
                        ForEach(segments, id: \.kind) { segment in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(color(for: segment.kind))
                                .frame(width: max(4, geometry.size.width * CGFloat(segment.count) / CGFloat(totalCount)))
                        }
                    }
                }
                .frame(height: 10)
            }

            VStack(spacing: 6) {
                ForEach(segments, id: \.kind) { segment in
                    let stats = summary.stats(for: segment.kind)
                    HStack(spacing: 8) {
                        Circle()
                            .fill(color(for: segment.kind))
                            .frame(width: 8, height: 8)
                        Text(segment.kind.statsDisplayName)
                            .font(.caption)
                        Spacer()
                        Text(FileCountFormatting.files(stats.fileCount))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(ByteCountFormatting.string(for: stats.bytesSaved))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                            .frame(minWidth: 56, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func color(for kind: SupportedMediaKind) -> Color {
        switch kind {
        case .image: return .blue
        case .video: return .purple
        case .pdf: return .orange
        case .gif: return .pink
        case .unsupported: return .gray
        }
    }
}

struct StatsMonthlyChartView: View {
    let monthly: [MonthlyStats]

    private var chartMonths: [MonthlyStats] {
        Array(monthly.prefix(12).reversed())
    }

    private var maxBytesSaved: Int64 {
        max(chartMonths.map(\.bytesSaved).max() ?? 0, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Monthly savings")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            if chartMonths.isEmpty {
                Text("No monthly data yet.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(chartMonths) { month in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.green.opacity(0.75))
                                .frame(
                                    maxWidth: .infinity,
                                    minHeight: 4,
                                    idealHeight: barHeight(for: month.bytesSaved),
                                    maxHeight: 72
                                )

                            Text(shortMonthLabel(for: month))
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .help("\(month.displayLabel): \(ByteCountFormatting.string(for: month.bytesSaved)) saved")
                    }
                }
                .frame(height: 96, alignment: .bottom)
            }
        }
    }

    private func barHeight(for bytesSaved: Int64) -> CGFloat {
        let ratio = Double(bytesSaved) / Double(maxBytesSaved)
        return max(4, 72 * ratio)
    }

    private func shortMonthLabel(for month: MonthlyStats) -> String {
        var components = DateComponents()
        components.year = month.year
        components.month = month.month
        components.day = 1
        guard let date = Calendar.current.date(from: components) else {
            return "\(month.month)"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: date)
    }
}

struct SettingsStatsView: View {
    let summary: StatsSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StatsKPIGrid(summary: summary)

            if hasKindStats {
                Divider()
                StatsKindDistributionView(summary: summary)
            }

            if !summary.monthly.isEmpty {
                Divider()
                StatsMonthlyChartView(monthly: summary.monthly)
            }
        }
    }

    private var hasKindStats: Bool {
        SupportedMediaKind.statsKinds.contains { summary.stats(for: $0).fileCount > 0 }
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
