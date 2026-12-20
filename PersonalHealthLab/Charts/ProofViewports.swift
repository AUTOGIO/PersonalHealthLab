// Layer: Charts — Tier 1 and Tier 2 proof viewports. Series come from ViewportDataProviding. These views do not load fixtures.

import Charts
import SwiftUI

struct HRVRestingHeartRateViewport: View, Viewport {
    static let viewportID = "synthetic.hrv-resting-hr"
    static let viewportTier = ViewportTier.tier1

    var id: String { Self.viewportID }
    var tier: ViewportTier { Self.viewportTier }
    var title: String { "HRV SDNN and resting heart rate" }

    @Environment(AppState.self) private var appState

    var body: some View {
        let pair = appState.data.alignedNights(timeframe: appState.timeframe)
        LinkedTrends(pair: pair)
            .id(appState.timeframe.rawValue + String(appState.usingImportedData))
    }
}

private struct LinkedTrends: View {
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    let pair: AlignedNightPair
    @State private var selection: Date?
    @State private var dots = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Toggle("Samples", isOn: $dots).toggleStyle(.checkbox)
                Spacer()
                Button("Latest") { selection = nil }.disabled(selection == nil)
            }
            .font(.caption)
            seriesChart(pair.hrv, tint: theme.ink)
            seriesChart(pair.restingHeartRate, tint: .orange)
            Text("Drag either plot to inspect the nearest sample in each series.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func seriesChart(_ series: TimeSeries, tint: Color) -> some View {
        let sample = selection.flatMap { series.nearest(to: $0) } ?? series.points.last
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(series.displayName).font(.headline).metricHover(series.sourceInfo)
                Spacer()
                if let sample {
                    Text(sample.value.formatted(.number.precision(.fractionLength(1))) + " " + series.unit)
                        .font(.title3.monospacedDigit().bold()).foregroundStyle(tint)
                }
            }
            if let sample {
                Text(sample.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                GraphExplanation(series.displayName,fake:series.sourceInfo == MetricOrigin.simulated) {
                    "Read time across and \(series.displayName) vertically. Drag to link the nearest observations.\n\n" + GraphReading.stats(series.points.map(\.value),series.unit) + "\n\n" + series.sourceInfo
                }
                ChartGuide("Read time from left to right. Drag to compare the closest samples on the two traces.")
                Chart {
                    LinePlot(series.points, x: .value("Time", \.date), y: .value(series.displayName, \.value))
                        .foregroundStyle(tint)
                    if dots {
                        PointPlot(series.points, x: .value("Time", \.date), y: .value(series.displayName, \.value))
                            .symbolSize(14).foregroundStyle(tint)
                    }
                    if let selection {
                        RuleMark(x: .value("Cursor", selection))
                            .foregroundStyle(.white.opacity(0.5)).lineStyle(StrokeStyle(dash: [4, 3]))
                    }
                    PointMark(x: .value("Time", sample.date), y: .value(series.displayName, sample.value))
                        .symbolSize(65).foregroundStyle(tint)
                }
                .chartXScale(domain: pair.xDomain)
                .chartXSelection(value: $selection)
                .chartPlotStyle { $0.background(tint.opacity(0.035)) }
                .chartXAxis { nightAxis }
                .chartYAxis { valueAxis }
                .frame(height: 146).metricHover(series.sourceInfo)
            } else {
                Text("No samples available").foregroundStyle(.secondary).frame(height: 146).metricHover(series.sourceInfo)
            }
        }
    }

    private var nightAxis: some AxisContent {
        AxisMarks(values: .automatic) { _ in
            AxisGridLine().foregroundStyle(Color.white.opacity(0.12))
            AxisTick().foregroundStyle(Color.white.opacity(0.4))
            AxisValueLabel()
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.white.opacity(0.85))
        }
    }

    private var valueAxis: some AxisContent {
        AxisMarks(position: .leading) { _ in
            AxisGridLine().foregroundStyle(Color.white.opacity(0.12))
            AxisValueLabel()
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.white.opacity(0.85))
        }
    }

}

struct SleepRecoveryScatterViewport: View, Viewport {
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    static let viewportID = "synthetic.sleep-recovery-scatter"
    static let viewportTier = ViewportTier.tier2

    var id: String { Self.viewportID }
    var tier: ViewportTier { Self.viewportTier }
    var title: String { "Sleep duration, HRV SDNN, resting heart rate" }

    @Environment(AppState.self) private var appState

    @State private var size = 0.04

    var body: some View {
        let scatter = appState.data.sleepRecoveryScatter(timeframe: appState.timeframe)
        VStack(alignment: .leading, spacing: 8) {
            Text(appState.usingImportedData ? "Imported data" : "Synthetic demo data")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(scatter.points.count) nights. Drag to rotate. No fitted surface.")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Text("X \(scatter.xLabel) (\(scatter.xUnit)) · Y \(scatter.yLabel) (\(scatter.yUnit)) · Z \(scatter.zLabel) (\(scatter.zUnit))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            GraphExplanation(scatter.title,fake:!appState.usingImportedData) {
                let x = GraphReading.stats(scatter.points.map(\.x),scatter.xUnit)
                let y = GraphReading.stats(scatter.points.map(\.y),scatter.yUnit)
                let z = GraphReading.stats(scatter.points.map(\.z),scatter.zUnit)
                return "One point per night. Rotate to separate overlapping observations. No fitted mesh.\n\nX • \(scatter.xLabel) • \(x)\nY • \(scatter.yLabel) • \(y)\nZ • \(scatter.zLabel) • \(z)"
            }
            ChartGuide("Each point represents a night. Rotate to compare the three labeled measurements from different angles.")
            Chart3D(scatter.points) { point in
                PointMark(
                    x: .value(scatter.xLabel, point.x),
                    y: .value(scatter.yLabel, point.y),
                    z: .value(scatter.zLabel, point.z)
                )
                .symbol(.sphere)
                .symbolSize(size)
                .foregroundStyle(theme.ink)
            }
            .frame(height: 330).metricHover(MetricOrigin.simulated)
            HStack {
                Text("Point size").font(.caption)
                Slider(value: $size, in: 0.015...0.09).accessibilityLabel("Point size")
                Button("Reset size") { size = 0.04 }
            }
        }
        .accessibilityLabel("Synthetic 3D scatter of sleep duration, HRV SDNN, and resting heart rate")
    }
}
