import Charts
import SwiftUI

/// Three recorded pair scatters for the matched days already built by the 3D explorer.
struct PairScatterCharts: View {
    let names: [String]
    let units: [String: String]
    let days: [Date]
    let series: [[Date: Double]]
    let fake: Bool
    let selected: Date?
    let pick: (Date) -> Void

    @State private var hideShortSleep = false
    @State private var showTrend = false
    @State private var hover: Date?
    @State private var hoverPair: Int?

    private struct Pair: Identifiable {
        let id: Int
        let x: Int
        let y: Int
        let color: Int
    }

    private struct Sample {
        let day: Date
        let x: Double
        let y: Double
        let z: Double
    }

    private let pairs = [
        Pair(id: 0, x: 0, y: 1, color: 2),
        Pair(id: 1, x: 0, y: 2, color: 1),
        Pair(id: 2, x: 1, y: 2, color: 0)
    ]

    private var sleepIndex: Int? { names.firstIndex(of: "Sleep") }

    private var visibleDays: [Date] {
        guard hideShortSleep, let sleepIndex, series.indices.contains(sleepIndex) else { return days }
        return PairScatterMath.excludingShortSleep(days, sleep: series[sleepIndex])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if sleepIndex != nil {
                    Toggle("Hide sleep < 3 h", isOn: $hideShortSleep)
                }
                Toggle("Trend line", isOn: $showTrend)
            }
            .controlSize(.small)
            GraphExplanation("2D • " + names.joined(separator: " × "), fake: fake) {
                PairScatterMath.reading(names: names, units: units, days: visibleDays, series: series)
            }
            ChartGuide("Each point is one matched day. Color is the third reading. No estimated points between days.")
            if names.count != 3 || series.count != 3 || visibleDays.isEmpty {
                ContentUnavailableView("No matched days", systemImage: "chart.dots.scatter")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12)], spacing: 12) {
                    ForEach(pairs) { pair in
                        chart(pair)
                    }
                }
            }
        }
    }

    private func chart(_ pair: Pair) -> some View {
        let rows = samples(pair)
        let zs = rows.map(\.z)
        let low = zs.min() ?? 0
        let high = zs.max() ?? 0
        let xTitle = PairScatterMath.axis(names[pair.x], units)
        let yTitle = PairScatterMath.axis(names[pair.y], units)
        let trend = trendSegment(rows)
        return VStack(alignment: .leading, spacing: 6) {
            Text(xTitle + " vs " + yTitle).font(.headline)
            Text("n = \(rows.count)").font(.caption.monospacedDigit())
            Text(PairScatterMath.association(rows.map(\.x), rows.map(\.y)))
                .font(.caption.monospacedDigit())
            Chart {
                ForEach(rows, id: \.day) { row in
                    PointMark(x: .value(xTitle, row.x), y: .value(yTitle, row.y))
                        .symbolSize(isSelected(row.day) ? 80 : 28)
                        .foregroundStyle(ink(row.z, low: low, high: high))
                }
                if let trend {
                    LineMark(x: .value(xTitle, trend.x0), y: .value(yTitle, trend.y0), series: .value("Fit", "trend"))
                        .foregroundStyle(.white)
                    LineMark(x: .value(xTitle, trend.x1), y: .value(yTitle, trend.y1), series: .value("Fit", "trend"))
                        .foregroundStyle(.white)
                }
            }
            .chartXAxisLabel(xTitle)
            .chartYAxisLabel(yTitle)
            .chartLegend(.hidden)
            .frame(height: 220)
            .chartOverlay { proxy in
                GeometryReader { geo in
                    ZStack {
                        Color.clear.contentShape(Rectangle())
                            .onContinuousHover { phase in
                                if case .active(let location) = phase {
                                    let day = nearest(location, rows: rows, proxy: proxy, geo: geo)
                                    hover = day
                                    hoverPair = day == nil ? nil : pair.id
                                } else if hoverPair == pair.id {
                                    hover = nil
                                    hoverPair = nil
                                }
                            }
                            .simultaneousGesture(SpatialTapGesture().onEnded { event in
                                if let day = nearest(event.location, rows: rows, proxy: proxy, geo: geo) {
                                    pick(day)
                                }
                            })
                        if hoverPair == pair.id, let hover, let row = rows.first(where: { $0.day == hover }),
                           let plot = proxy.plotFrame, let point = proxy.position(for: (x: row.x, y: row.y)) {
                            let origin = geo[plot].origin
                            Text(label(hover))
                                .font(.callout.monospacedDigit())
                                .padding(9)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
                                .fixedSize()
                                .position(
                                    x: min(geo.size.width - 110, max(110, origin.x + point.x + 115)),
                                    y: min(geo.size.height - 50, max(50, origin.y + point.y))
                                )
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            .accessibilityLabel(xTitle + " versus " + yTitle + ", colored by " + names[pair.color])
            legend(pair, low: low, high: high)
        }
    }

    private func samples(_ pair: Pair) -> [Sample] {
        visibleDays.compactMap { day in
            guard let x = series[pair.x][day], let y = series[pair.y][day], let z = series[pair.color][day] else { return nil }
            return Sample(day: day, x: x, y: y, z: z)
        }
    }

    private func isSelected(_ day: Date) -> Bool {
        guard let selected else { return false }
        return Calendar.current.isDate(selected, inSameDayAs: day)
    }

    private func ink(_ z: Double, low: Double, high: Double) -> Color {
        let t = high == low ? 0.5 : min(1, max(0, (z - low) / (high - low)))
        return Color(
            red: 0.045 + (1 - 0.045) * t,
            green: 0.2 + (0.63 - 0.2) * t,
            blue: 0.52 + (0.16 - 0.52) * t
        )
    }

    private func legend(_ pair: Pair, low: Double, high: Double) -> some View {
        HStack(spacing: 6) {
            Text(PairScatterMath.axis(names[pair.color], units))
            Text(display(low))
            LinearGradient(colors: [ink(low, low: low, high: high), ink(high, low: low, high: high)], startPoint: .leading, endPoint: .trailing)
                .frame(height: 8)
                .clipShape(Capsule())
            Text(display(high))
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
    }

    private func label(_ day: Date) -> String {
        day.formatted(date: .abbreviated, time: .omitted) + "\n" + names.indices.map { index in
            let value = series[index][day].map(display) ?? "—"
            return names[index] + " " + value + " " + (units[names[index]] ?? "")
        }.joined(separator: "\n")
    }

    private func display(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    /// Two endpoints of the least-squares segment, only while the trend toggle is on.
    private func trendSegment(_ rows: [Sample]) -> (x0: Double, y0: Double, x1: Double, y1: Double)? {
        guard showTrend, let fit = PairScatterMath.leastSquares(rows.map(\.x), rows.map(\.y)) else { return nil }
        let xs = rows.map(\.x)
        guard let lo = xs.min(), let hi = xs.max(), hi > lo else { return nil }
        return (lo, fit.intercept + fit.slope * lo, hi, fit.intercept + fit.slope * hi)
    }

    private func nearest(_ location: CGPoint, rows: [Sample], proxy: ChartProxy, geo: GeometryProxy) -> Date? {
        guard let plot = proxy.plotFrame else { return nil }
        let origin = geo[plot].origin
        var best = 14.0
        var found: Date?
        for row in rows {
            guard let point = proxy.position(for: (x: row.x, y: row.y)) else { continue }
            let distance = hypot(origin.x + point.x - location.x, origin.y + point.y - location.y)
            if distance < best {
                best = distance
                found = row.day
            }
        }
        return found
    }
}
