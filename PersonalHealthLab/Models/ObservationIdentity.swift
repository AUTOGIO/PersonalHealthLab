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

    private static func stamp(_ date: Date) -> String {
        String(date.timeIntervalSinceReferenceDate)
    }
}
