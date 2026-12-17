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
    @State private var selection: Date?

    var body: some View {
        let pair = appState.data.alignedNights(timeframe: appState.timeframe)
        VStack(alignment: .leading, spacing: 8) {
            Text(appState.usingImportedData ? "Imported data" : "Synthetic demo data")
                .font(.caption)
                .foregroundStyle(.secondary)
            readout(pair)
            seriesChart(pair.hrv, domain: pair.xDomain, tint: Color(red: 0.35, green: 0.78, blue: 0.95))
            seriesChart(pair.restingHeartRate, domain: pair.xDomain, tint: Color(red: 0.95, green: 0.72, blue: 0.35))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Synthetic HRV SDNN and resting heart rate")
    }

    private func readout(_ pair: AlignedNightPair) -> some View {
        Group {
            if let selection,
               let hrv = pair.hrv.nearest(to: selection),
               let resting = pair.restingHeartRate.nearest(to: selection) {
                HStack(spacing: 16) {
                    Text(hrv.date.formatted(Self.nightFormat)).monospacedDigit()
                    Text("HRV \(hrv.value.formatted(.number.precision(.fractionLength(1)))) ms").monospacedDigit()
                    Text("Resting HR \(resting.value.formatted(.number.precision(.fractionLength(1)))) count/min").monospacedDigit()
                }
                .font(.callout)
            } else {
                Text("Drag across either chart. The vertical line stays on the same night in both.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func seriesChart(_ series: TimeSeries, domain: ClosedRange<Date>, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(series.displayName) (\(series.unit))")
                .font(.headline)
            Chart {
                LinePlot(
                    series.points,
                    x: .value("Night", \.date),
                    y: .value(series.displayName, \.value)
                )
                .foregroundStyle(tint)
                if let selection {
                    RuleMark(x: .value("Selected night", selection))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                }
            }
            .chartXScale(domain: domain)
            .chartXSelection(value: $selection)
            .chartPlotStyle { plot in
                plot.background(Color.black)
            }
            .chartXAxis { nightAxis }
            .chartYAxis { valueAxis }
            .frame(minHeight: 200)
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

    private static let nightFormat = Date.FormatStyle(
        date: .abbreviated,
        time: .omitted,
        timeZone: TimeZone(secondsFromGMT: 0)!
    )
}

struct SleepRecoveryScatterViewport: View, Viewport {
    static let viewportID = "synthetic.sleep-recovery-scatter"
    static let viewportTier = ViewportTier.tier2

    var id: String { Self.viewportID }
    var tier: ViewportTier { Self.viewportTier }
    var title: String { "Sleep duration, HRV SDNN, resting heart rate" }

    @Environment(AppState.self) private var appState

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
            Chart3D(scatter.points) { point in
                PointMark(
                    x: .value(scatter.xLabel, point.x),
                    y: .value(scatter.yLabel, point.y),
                    z: .value(scatter.zLabel, point.z)
                )
                .symbol(.sphere)
                .symbolSize(0.04)
                .foregroundStyle(Color(red: 0.45, green: 0.78, blue: 0.95))
            }
            .frame(minHeight: 360)
        }
        .accessibilityLabel("Synthetic 3D scatter of sleep duration, HRV SDNN, and resting heart rate")
    }
}
