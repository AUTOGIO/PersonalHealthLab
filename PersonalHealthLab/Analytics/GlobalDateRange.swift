// Global date-range filter shared by analytical workspaces. Day keys are yyyy-MM-dd.
import Foundation

nonisolated struct GlobalDateRange: Equatable, Sendable {
    var startDay: String?
    var endDay: String?

    static let all = GlobalDateRange(startDay: nil, endDay: nil)
    var isActive: Bool { startDay != nil || endDay != nil }
    var label: String {
        switch (startDay, endDay) {
        case (nil, nil): return "All in scope"
        case let (start?, nil): return "From \(start)"
        case let (nil, end?): return "Through \(end)"
        case let (start?, end?): return "\(start) – \(end)"
        }
    }

    func includes(_ key: String) -> Bool {
        let day = String(key.prefix(10))
        guard day.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else { return false }
        if let startDay, day < startDay { return false }
        if let endDay, day > endDay { return false }
        return true
    }

    func filter<T>(_ rows: [String: T]) -> [String: T] { rows.filter { includes($0.key) } }

    func snapshot(_ original: HealthSnapshot) -> HealthSnapshot {
        guard isActive else { return original }
        var scoped = HealthSnapshot(
            series: original.series.mapValues { filter($0) }.filter { !$0.value.isEmpty },
            ecgs: filter(original.ecgs))
        scoped.dayZone = original.dayZone
        scoped.origins = original.origins?.mapValues { filter($0) }.filter { !$0.value.isEmpty }
        scoped.rejectedUnits = nil
        scoped.hourlyPulse = original.hourlyPulse.map { filter($0) }
        scoped.sleepStages = original.sleepStages.map { filter($0) }
        scoped.ecgDetails = original.ecgDetails.map { filter($0) }
        scoped.seriesUnits = original.seriesUnits
        return scoped
    }

    /// Drill-down: narrow to the last `days` ending at the current end (or `anchor`).
    func drilled(days: Int, anchor: String?) -> GlobalDateRange {
        guard let endKey = endDay ?? anchor, let end = StudyScope.date(endKey),
              let start = Calendar.current.date(byAdding: .day, value: 1 - max(1, days), to: end)
        else { return self }
        return GlobalDateRange(startDay: LocalDay.key(start), endDay: endKey)
    }

    /// Drill-up: widen by `days` on the start side.
    func widened(days: Int) -> GlobalDateRange {
        guard let startDay, let start = StudyScope.date(startDay),
              let earlier = Calendar.current.date(byAdding: .day, value: -max(1, days), to: start)
        else { return .all }
        return GlobalDateRange(startDay: LocalDay.key(earlier), endDay: endDay)
    }

    static func last(days: Int, anchor: String?) -> GlobalDateRange {
        GlobalDateRange.all.drilled(days: days, anchor: anchor)
    }
}

nonisolated enum DisclaimerText {
    static let short = "Not a medical diagnosis. Descriptive only — share with your doctor."
    static let long = "Personal Health Lab summarizes recorded data descriptively. It does not diagnose, classify, or give medical advice, and it cannot replace a physician. Anything that looks unusual should be discussed with your doctor."
    static let storageKey = "disclaimerDismissed-v1"
}
