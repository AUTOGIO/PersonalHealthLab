// Layer: Analytics — pair associations for the 2D explorer.
// Views show these numbers. They do not compute them.
// No thresholds, no clinical ranges, no classification.

import Foundation

nonisolated enum PairScatterMath {
    /// Spearman ρ: Pearson r of average ranks. Nil when counts differ, n < 3, or a series has no variation.
    static func spearman(_ x: [Double], _ y: [Double]) -> Double? {
        guard x.count == y.count else { return nil }
        return HealthStatistics.pearson(ranks(x), ranks(y))
    }

    /// Ordinary least squares of y on x. Nil when counts differ, n < 2, or x has no variation.
    static func leastSquares(_ x: [Double], _ y: [Double]) -> (slope: Double, intercept: Double)? {
        guard x.count == y.count, x.count >= 2 else { return nil }
        let n = Double(x.count)
        let meanX = x.reduce(0, +) / n
        let meanY = y.reduce(0, +) / n
        var numerator = 0.0
        var denominator = 0.0
        for index in x.indices {
            let dx = x[index] - meanX
            numerator += dx * (y[index] - meanY)
            denominator += dx * dx
        }
        guard denominator > 0 else { return nil }
        let slope = numerator / denominator
        return (slope, meanY - slope * meanX)
    }

    /// Days whose recorded sleep is at least `hours`, in the original order.
    /// A day with no sleep value is left out.
    static func excludingShortSleep(_ days: [Date], sleep: [Date: Double], below hours: Double = 3) -> [Date] {
        days.filter { sleep[$0].map { $0 >= hours } ?? false }
    }

    /// `Not enough data` when Pearson r is unavailable. Otherwise both coefficients to three decimal places.
    static func association(_ x: [Double], _ y: [Double]) -> String {
        guard let r = HealthStatistics.pearson(x, y), let rho = spearman(x, y) else {
            return "Not enough data"
        }
        return "Pearson r = \(decimal(r))   Spearman ρ = \(decimal(rho))"
    }

    static func axis(_ name: String, _ units: [String: String]) -> String {
        let unit = units[name] ?? ""
        return unit.isEmpty ? name : name + " (" + unit + ")"
    }

    /// Plain-language reading for the three plotted pairs. Descriptive only.
    static func reading(names: [String], units: [String: String], days: [Date], series: [[Date: Double]]) -> String {
        var sections = [
            "Each point is one matched day. These charts plot the recorded pairs only. They do not add points between days.",
            "Color shows the third reading on that day, from its lowest plotted value to its highest.",
            "Pearson r is the linear association. Spearman ρ is the rank association. A line, when shown, is the least-squares fit through the plotted points. Association does not establish cause.",
            "Hide sleep < 3 h drops days under 3 hours from these 2D charts only."
        ]
        guard names.count == 3, series.count == 3 else {
            return sections.joined(separator: "\n\n") + "\n\n" + FeynmanNotes.chart(.pairs)
        }
        for (x, y, color) in [(0, 1, 2), (0, 2, 1), (1, 2, 0)] {
            var xs = [Double]()
            var ys = [Double]()
            for day in days {
                if let a = series[x][day], let b = series[y][day] {
                    xs.append(a)
                    ys.append(b)
                }
            }
            sections.append(axis(names[x], units) + " vs " + axis(names[y], units) + " • color " + axis(names[color], units) + "\nn = \(xs.count) • " + association(xs, ys))
        }
        return sections.joined(separator: "\n\n") + "\n\n" + FeynmanNotes.chart(.pairs)
    }

    static func decimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(3)))
    }

    /// Average 1-based ranks. Tied values share the mean of the ranks they span.
    private static func ranks(_ values: [Double]) -> [Double] {
        let order = values.indices.sorted { values[$0] < values[$1] }
        var ranked = Array(repeating: 0.0, count: values.count)
        var start = 0
        while start < order.count {
            var end = start
            while end + 1 < order.count, values[order[end + 1]] == values[order[start]] {
                end += 1
            }
            let average = Double(start + end + 2) / 2
            for index in start...end {
                ranked[order[index]] = average
            }
            start = end + 1
        }
        return ranked
    }
}
