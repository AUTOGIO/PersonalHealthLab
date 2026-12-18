import Foundation

nonisolated enum MetricOrigin {
    static let simulated = "FAKE • Generated example. No recording device."
    static let lab = "Source: saved Blood Tests record. Manual entry or document OCR • original method unavailable."

    static func label(_ source: String, _ device: String) -> String {
        func masked(_ text: String) -> String {
            text.replacingOccurrences(of: #"[^\s@]+@[^\s@’']+"#, with: "Private", options: .regularExpression)
        }
        let app = masked(source).trimmingCharacters(in: .whitespacesAndNewlines)
        var model = device.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = model.range(of: "name:", options: .caseInsensitive) {
            model = String(model[start.upperBound...].prefix { $0 != "," && $0 != ">" })
                .trimmingCharacters(in: .whitespaces)
        } else if model.contains("HKDevice") || model.contains("identifier:") {
            model = ""
        }
        if model == "Watch" && device.contains("manufacturer:Apple") { model = "Apple Watch" }
        model = masked(model)
        let parts = [app, model == app ? "" : model].filter { !$0.isEmpty }
        return parts.isEmpty ? "Unknown recorder" : parts.joined(separator: " · ")
    }
}

extension HealthSnapshot {
    func provenance(_ metric: String, days: [String]) -> String {
        let sources = origins?[metric] ?? [:]
        let labels = Set(days.flatMap { sources[$0] ?? [] }).sorted()
        let method = StoreSnapshot.summed.contains(metric) ? "daily total" :
            (["Sleep","Deep","Core","REM","Unspecified"].contains(metric) ? "merged sleep intervals" : "daily mean")
        let names = labels.isEmpty ? "No recorded source available" : labels.joined(separator: ", ")
        return "\(metric) • \(method)\nApple Health XML → \(names)"
    }
}
