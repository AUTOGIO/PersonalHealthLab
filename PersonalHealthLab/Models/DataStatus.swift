// Layer: Models — missing-data classification for persisted health records.

import Foundation

nonisolated enum DataStatus: String, Codable, CaseIterable, Equatable, Sendable {
    case recordedZero
    case unavailable
    case confirmedNoTherapy
    case missingRecord
    case invalidValue
    case unverifiedEntry
    case verified
}

nonisolated enum EntryMethod: String, Codable, CaseIterable, Equatable, Sendable {
    case manual
    case ocr
}
