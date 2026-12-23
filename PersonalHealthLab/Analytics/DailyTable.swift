// Layer: Analytics — one row per day and one column per metric, as delimited text for Excel.
// One-way export of the Terminal's daily series. Nothing is read back.

import Foundation

nonisolated enum DailyTable {
    /// Builds a delimited table from the snapshot's daily series.
    /// Rows are sorted oldest first. A missing value is an empty cell, never a zero.
    /// `decimal` is the decimal separator Excel expects for the Mac's locale.
    static func make(_ snapshot: HealthSnapshot, separator: String = "\t", decimal: String = ".") -> String {
        let names = snapshot.series.keys.sorted()
        let dates = Set(snapshot.series.values.flatMap(\.keys)).sorted()
        func cell(_ text: String) -> String {
            text.contains(separator) || text.contains("\"") || text.contains("\n")
                ? "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : text
        }
        func number(_ value: Double) -> String {
            guard value.isFinite else { return "" }
            var text = String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
            return decimal == "." ? text : text.replacingOccurrences(of: ".", with: decimal)
        }
        let header = [snapshot.dayZone.map { "Date (" + $0 + ")" } ?? "Date"] + names.map { name in
            let unit = snapshot.unit(for: name)
            return unit.isEmpty ? name : "\(name) (\(unit))"
        }
        var lines = [header.map(cell).joined(separator: separator)]
        for date in dates {
            let row = [date] + names.map { snapshot.series[$0]?[date].map(number) ?? "" }
            lines.append(row.map(cell).joined(separator: separator))
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
