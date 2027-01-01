// Layer: Views — every record type in the store: counts, date ranges, daily chart and latest records.
// Descriptive only. Reads the SwiftData store off the main thread.

import Charts
import os
import SwiftData
import SwiftUI

struct AllHealthDataView: View {
    let timeframe: Timeframe
    /// Changes when the dashboard feed rebuilds, so new imports show up.
    let revision: Int
    var scope:StudyScope = .history
    var onAISelection:((WorkspaceAISelection)->Void)? = nil
    @Environment(\.modelContext) private var modelContext
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    @State private var summaries: [MetricSummary] = []
    @State private var selection: String?
    @State private var detail: MetricDetail?
    @State private var loading = true
    @State private var message = ""
    private static let logger = Logger(subsystem: "local.healthlab.PersonalHealthLab", category: "allData")

    var body: some View {
        AnalyticalSurface {
            HSplitView {
                list.frame(minWidth: 380, idealWidth: 460)
                detailPane.frame(minWidth: 480)
            }
        }
        .task(id: revision) { await loadSummaries() }
        .task(id: selection) { await loadDetail() }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(loading ? "Reading the store…" : "\(summaries.count) record types • \(summaries.reduce(0) { $0 + $1.records }.formatted()) records")
                .font(.headline)
            if !message.isEmpty { Text(message).foregroundStyle(.orange) }
            Table(summaries, selection: $selection) {
                TableColumn("Type") { s in
                    HStack(spacing: 4) {
                        Text(s.name)
                        if s.curated { Image(systemName: "chart.xyaxis.line").foregroundStyle(.secondary).help("Also charted in the dashboard workspaces") }
                    }
                }
                TableColumn("Records") { s in Text(s.records.formatted()).monospacedDigit() }.width(70)
                TableColumn("From") { s in Text(s.first, format: .dateTime.day().month().year()) }.width(90)
                TableColumn("To") { s in Text(s.last, format: .dateTime.day().month().year()) }.width(90)
                TableColumn("Unit") { s in Text(s.unit) }.width(70)
            }
            .accessibilityIdentifier("all-data-table")
        }
    }

    @ViewBuilder
    private var detailPane: some View {
        if let id = selection, let summary = summaries.first(where: { $0.id == id }) {
            if let detail {
                let days = visible(detail.days)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(summary.name).font(.title2)
                        Text("\(summary.id) • \(detail.rule) • \(detail.unit)").font(.caption.monospaced()).foregroundStyle(.secondary)
                        if days.isEmpty {
                            Text("No values in this timeframe. Choose ALL to see every day.")
                        } else {
                            Chart(days) { d in
                                if detail.rule.hasPrefix("Daily mean") {
                                    LineMark(x: .value("Day", d.day, unit: .day), y: .value(detail.unit, d.value))
                                        .foregroundStyle(theme.ink)
                                    PointMark(x: .value("Day", d.day, unit: .day), y: .value(detail.unit, d.value))
                                        .foregroundStyle(theme.ink).symbolSize(14)
                                } else {
                                    BarMark(x: .value("Day", d.day, unit: .day), y: .value(detail.unit, d.value))
                                        .foregroundStyle(theme.ink)
                                }
                            }
                            .frame(height: 260)
                            .accessibilityIdentifier("all-data-chart")
                            let values = days.map(\.value)
                            Text("\(days.count) days • min \(format(values.min())) • mean \(format(values.reduce(0, +) / Double(values.count))) • max \(format(values.max())) \(detail.unit)")
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                        Text("Sources").font(.headline)
                        ForEach(detail.sources, id: \.name) { source in
                            Text("\(source.records.formatted())   \(MetricOrigin.label(source.name, ""))").monospacedDigit()
                        }
                        Text("Latest records").font(.headline)
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 3) {
                            ForEach(Array(detail.latest.enumerated()), id: \.offset) { _, row in
                                GridRow {
                                    Text(row.start, format: .dateTime.day().month().year().hour().minute())
                                    Text(row.value).monospacedDigit()
                                    Text(MetricOrigin.label(row.source, "")).foregroundStyle(.secondary)
                                }
                            }
                        }.font(.callout)
                    }.padding(.horizontal, 12)
                }
            } else {
                ProgressView()
            }
        } else {
            ContentUnavailableView("Choose a record type", systemImage: "tablecells",
                                   description: Text("Every type imported from Apple Health is listed, including the ones without a dashboard chart."))
        }
    }

    private func visible(_ days: [DailyValue]) -> [DailyValue] {
        guard let count = timeframe.dayCount, let last = days.last?.day,
              let start = Calendar.current.date(byAdding: .day, value: -(count - 1), to: last) else { return days }
        return days.filter { $0.day >= start }
    }

    private func format(_ value: Double?) -> String {
        value.map { $0.formatted(.number.precision(.fractionLength(0...2))) } ?? "–"
    }

    private func loadSummaries() async {
        let container = modelContext.container
        let lower = scope.lowerBound
        loading = true
        do {
            summaries = try await Task.detached(priority: .userInitiated) {
                try MetricCatalog.summaries(container:container,starting:lower)
            }.value
            message = summaries.isEmpty ? "No imported records yet. Connect the export folder or use Data Ingestion." : ""
            if selection == nil { selection = summaries.first?.id }
        } catch {
            Self.logger.error("Catalog failed: \(error.localizedDescription, privacy: .public)")
            message = "The store could not be read."
        }
        loading = false
    }

    private func loadDetail() async {
        detail = nil
        guard let id = selection else { onAISelection?(WorkspaceAISelection(workspace:.alldata)); return }
        let name = id == "sleepAnalysis" ? "Sleep" : StoreSnapshot.seriesNames[id] ?? MetricCatalog.displayName(id)
        onAISelection?(WorkspaceAISelection(workspace:.alldata,metrics:[name]))
        let container = modelContext.container
        let calendar = Calendar.current
        let lower = scope.lowerBound
        do {
            detail = try await Task.detached(priority: .userInitiated) {
                try MetricCatalog.detail(container:container,metricID:id,calendar:calendar,starting:lower)
            }.value
        } catch {
            Self.logger.error("Detail failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
