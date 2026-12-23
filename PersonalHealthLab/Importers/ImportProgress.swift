// Layer: Importers — progress snapshot and status types for the Apple Health importer.

import Foundation

nonisolated enum ImportStatus: String, Codable, Sendable, Equatable {
    case running
    case completed
    case failed
    case cancelled
}

nonisolated struct ImportProgressSnapshot: Sendable, Equatable {
    var recordsRead: Int = 0
    var recordsImported: Int = 0
    var duplicateCount: Int = 0
    var unsupportedCount: Int = 0
    var invalidCount: Int = 0
    var bytesProcessed: Int64 = 0
    var totalBytes: Int64 = 0
    var isComplete: Bool = false
    var isCancelled: Bool = false
    var isFailed: Bool = false
    var errorDescription: String?

    var megabytesProcessed: Double { Double(bytesProcessed) / (1_024 * 1_024) }
    var totalMegabytes: Double { Double(totalBytes) / (1_024 * 1_024) }
}

nonisolated struct ImportBatchResult: Sendable {
    var recordsRead: Int
    var recordsImported: Int
    var duplicateCount: Int
    var unsupportedCount: Int
    var invalidCount: Int
    var workoutsImported: Int
    var durationSeconds: Double
    var peakMemoryBytes: Int64
    var status: ImportStatus
    var errorDescription: String?
}

nonisolated struct PerTypeCounts: Codable, Sendable, Equatable {
    var read: Int = 0
    var imported: Int = 0
    var duplicate: Int = 0
    var invalid: Int = 0
    /// Part of `imported`: records that replace a stored version. Nil when not compared.
    var changed: Int?
    /// Stored records that the file no longer holds. Nil when not compared.
    var missing: Int?
}
