// Layer: Data — how a recorded number becomes the canonical number. No network and no real samples.

import Foundation

nonisolated enum RecordedQuantity {
    static let breathingUnits: Set<String> = ["count","count/h","events/h"]
    static func display(metricID:String,raw:String,unit:String) -> String {
        if unit == "%", let result = canonical(metricID:metricID,originalValue:raw,originalUnit:unit) {
            return "\(result.value.formatted())% (XML fraction \(raw))"
        }
        return "\(raw) \(unit)"
    }

    /// Apple Health writes every percent-type identifier as a 0–1 fraction while
    /// the unit attribute stays `%`. This method multiplies the raw number by 100
    /// whenever the unit is `%`, regardless of the metric or value magnitude.
    /// A value that is not a number returns nil.
    static func canonical(metricID: String, originalValue: String, originalUnit: String) -> (value: Double, unit: String)? {
        if metricID == "appleSleepingBreathingDisturbances", !breathingUnits.contains(originalUnit) { return nil }
        guard let number = Double(originalValue), number.isFinite else { return nil }
        if originalUnit == "%" {
            return (number * 100, "%")
        }
        return (number, originalUnit)
    }
}
