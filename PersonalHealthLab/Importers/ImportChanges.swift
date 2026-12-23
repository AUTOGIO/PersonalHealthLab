// Layer: Importers — what one import changed, per metric, compared with the records already stored.

import Foundation

/// One line of the "What changed" table. `changed` and `missing` are nil when the import did not
/// finish, or finished before the app compared imports.
nonisolated struct ImportChangeRow: Identifiable, Sendable, Equatable {
    var metricID: String
    var added: Int
    var changed: Int?
    var missing: Int?
    var id: String { metricID }
}

nonisolated enum ImportChanges {
    static func perType(_ json: String?) -> [String: PerTypeCounts] {
        guard let data = json?.data(using: .utf8) else { return [:] }
        return (try? JSONDecoder().decode([String: PerTypeCounts].self, from: data)) ?? [:]
    }

    /// Metrics with at least one difference, sorted by ID.
    static func rows(perTypeJSON: String?) -> [ImportChangeRow] {
        perType(perTypeJSON).compactMap { id, count in
            let changed = count.changed ?? 0
            let missing = count.missing ?? 0
            guard count.imported > 0 || missing > 0 else { return nil }
            return ImportChangeRow(metricID: id, added: count.imported - changed, changed: count.changed, missing: count.missing)
        }
        .sorted { $0.metricID < $1.metricID }
    }

    /// Adds changed and missing counts to `perType`. Keys are comparison keys.
    /// Changed: a new record takes the place of a stored one that the file no longer holds.
    /// Missing: a stored record that is not in the file and has no replacement there.
    static func record(added: Set<String>, stored: Set<String>, unseen: Set<String>, in perType: inout [String: PerTypeCounts]) {
        for id in perType.keys {
            perType[id]?.changed = 0
            perType[id]?.missing = 0
        }
        guard !unseen.isEmpty else { return }
        let unseenSlots = Set(unseen.map(ObservationIdentity.slot))
        var filled = Set<String>()
        for key in added {
            let slot = ObservationIdentity.slot(key)
            guard unseenSlots.contains(slot) else { continue }
            filled.insert(slot)
            perType[ObservationIdentity.metricID(key), default: PerTypeCounts()].changed = (perType[ObservationIdentity.metricID(key)]?.changed ?? 0) + 1
        }
        for key in stored where !unseen.contains(key) {
            let slot = ObservationIdentity.slot(key)
            if unseenSlots.contains(slot) { filled.insert(slot) }
        }
        for key in unseen where !filled.contains(ObservationIdentity.slot(key)) {
            let id = ObservationIdentity.metricID(key)
            var count = perType[id] ?? PerTypeCounts(changed: 0)
            count.missing = (count.missing ?? 0) + 1
            perType[id] = count
        }
    }
}
