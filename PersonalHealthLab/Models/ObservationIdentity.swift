// Layer: Models — identity key for one recorded sample. The raw recorded strings are part of the key. The canonical number is not.

import Foundation

nonisolated enum ObservationIdentity {
    private static let separator = "\u{1f}"

    /// Composite key when no sync identifier is available. Same inputs produce the same key.
    /// `originalValue` and `originalUnit` are the raw strings from the source, unchanged.
    /// The canonical number and unit are not included.
    static func recordKey(
        metricID: String,
        sourceName: String,
        sourceVersion: String,
        deviceName: String,
        sourceRecordIdentifier: String,
        originalValue: String,
        originalUnit: String,
        creationDate: Date,
        start: Date,
        end: Date
    ) -> String {
        [
            metricID,
            sourceName,
            sourceVersion,
            deviceName,
            sourceRecordIdentifier,
            originalValue,
            originalUnit,
            stamp(creationDate),
            stamp(start),
            stamp(end),
        ].joined(separator: separator)
    }

    /// Sync-based key when `HKMetadataKeySyncIdentifier` and `HKMetadataKeySyncVersion`
    /// are present on the record. This key is shorter and survives re-exports because the
    /// sync pair is stable across Apple Health databases.
    static func syncRecordKey(
        metricID: String,
        sourceName: String,
        syncIdentifier: String,
        syncVersion: Int
    ) -> String {
        [
            metricID,
            sourceName,
            syncIdentifier,
            String(syncVersion),
        ].joined(separator: separator)
    }

    /// The key used to compare records across exports. Apple Health writes the address of a temporary
    /// object in the device text (`HKDevice: 0x…`), and it can differ in every export. Stored keys keep
    /// the raw text, so only the comparison drops it.
    static func comparisonKey(_ recordKey: String) -> String {
        guard let marker = recordKey.range(of: "HKDevice: 0x", options: .literal) else { return recordKey }
        let tail = recordKey[marker.upperBound...].drop { $0.isHexDigit }
        return recordKey[..<marker.lowerBound] + "HKDevice: " + tail
    }

    static func metricID(_ key: String) -> String {
        String(key.prefix { $0 != "\u{1f}" })
    }

    /// What stays the same when a record is edited: metric, source and time, or metric, source and
    /// sync identifier for a sync-based key.
    static func slot(_ key: String) -> String {
        let parts = key.split(separator: "\u{1f}", omittingEmptySubsequences: false)
        if parts.count == 10 { return [parts[0], parts[1], parts[8], parts[9]].joined(separator: separator) }
        return parts.dropLast().joined(separator: separator)
    }

    static func workoutKey(activityType: String, start: Date, end: Date) -> String {
        [activityType, stamp(start), stamp(end)].joined(separator: separator)
    }

    private static func stamp(_ date: Date) -> String {
        String(date.timeIntervalSinceReferenceDate)
    }
}
