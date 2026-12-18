// Layer: Analytics — descriptive statistics on Accelerate. Views show these numbers; they do not compute them.
// No thresholds, no clinical ranges, no classification.

import Accelerate
import Foundation

nonisolated enum HealthStatistics {
    /// Count, mean, sample standard deviation (n − 1), minimum and maximum.
    struct Summary: Equatable, Sendable {
        var count: Int
        var mean: Double
        var standardDeviation: Double?
        var minimum: Double
        var maximum: Double
    }

    /// Pearson r over the days both series share, with that day count.
    struct Pairing: Equatable, Sendable {
        var r: Double?
        var sharedDays: Int
    }

    /// Minimum shared days before a correlation is reported.
    static let minimumPairs = 3

    static func summary(_ values: [Double]) -> Summary? {
        let v = values.filter(\.isFinite)
        guard !v.isEmpty else { return nil }
        let mean = vDSP.mean(v)
        var sd: Double?
        if v.count > 1 {
            let centered = vDSP.add(-mean, v)
            sd = (vDSP.sumOfSquares(centered) / Double(v.count - 1)).squareRoot()
        }
        return Summary(count: v.count, mean: mean, standardDeviation: sd, minimum: vDSP.minimum(v), maximum: vDSP.maximum(v))
    }

    /// Pearson correlation of two equal-length samples. Nil below `minimumPairs` or with no variation.
    static func pearson(_ x: [Double], _ y: [Double]) -> Double? {
        guard x.count == y.count, x.count >= minimumPairs else { return nil }
        let a = vDSP.add(-vDSP.mean(x), x)
        let b = vDSP.add(-vDSP.mean(y), y)
        let scale = (vDSP.dot(a, a) * vDSP.dot(b, b)).squareRoot()
        return scale > 0 ? vDSP.dot(a, b) / scale : nil
    }

    /// Aligns two daily series on shared keys, then correlates them.
    static func pearson<Key: Hashable & Comparable>(_ x: [Key: Double], _ y: [Key: Double]) -> Pairing {
        let days = x.keys.filter { y[$0] != nil }.sorted()
        return Pairing(r: pearson(days.map { x[$0]! }, days.map { y[$0]! }), sharedDays: days.count)
    }

    /// The person's own trailing baseline: days in `[day − window, day)`, excluding `day` itself.
    static func baseline(_ series: [Date: Double], before day: Date, windowDays: Int = 28, calendar: Calendar = .current) -> Summary? {
        guard let from = calendar.date(byAdding: .day, value: -windowDays, to: day) else { return nil }
        return summary(series.filter { $0.key >= from && $0.key < day }.map(\.value))
    }
}
