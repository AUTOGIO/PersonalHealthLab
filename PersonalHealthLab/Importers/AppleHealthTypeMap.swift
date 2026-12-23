// Layer: Importers — HealthKit type identifier to metric registry ID.

import Foundation

nonisolated enum AppleHealthTypeMap {
    /// Maps HealthKit type identifiers from Apple Health XML exports to the
    /// metric registry IDs used by the store. These types have curated registry
    /// entries and dashboard charts. Other HealthKit record types are still
    /// imported under a derived ID (see `derivedMetricID`) and appear in All Health Data.
    static let supportedTypes: [String: String] = [
        "HKQuantityTypeIdentifierHeartRate": "heartRate",
        "HKQuantityTypeIdentifierRestingHeartRate": "restingHeartRate",
        "HKQuantityTypeIdentifierHeartRateVariabilitySDNN": "heartRateVariabilitySDNN",
        "HKQuantityTypeIdentifierRespiratoryRate": "respiratoryRate",
        "HKQuantityTypeIdentifierOxygenSaturation": "oxygenSaturation",
        "HKCategoryTypeIdentifierSleepAnalysis": "sleepAnalysis",
        "HKQuantityTypeIdentifierVO2Max": "vo2Max",
        "HKQuantityTypeIdentifierAppleSleepingBreathingDisturbances": "appleSleepingBreathingDisturbances",
        "HKQuantityTypeIdentifierAppleSleepingWristTemperature": "appleSleepingWristTemperature",
        "HKQuantityTypeIdentifierBodyMass": "bodyMass",
        "HKQuantityTypeIdentifierBloodPressureSystolic": "bloodPressureSystolic",
        "HKQuantityTypeIdentifierBloodPressureDiastolic": "bloodPressureDiastolic",
        "HKQuantityTypeIdentifierAppleExerciseTime": "appleExerciseTime",
        "HKQuantityTypeIdentifierRunningPower": "runningPower",
    ]

    /// Category type identifiers whose `value` attribute is a string, not a number.
    static let categoryTypes: Set<String> = [
        "HKCategoryTypeIdentifierSleepAnalysis",
    ]

    /// HealthKit identifier prefixes that the importer accepts for any record type.
    static let genericPrefixes = ["HKQuantityTypeIdentifier", "HKCategoryTypeIdentifier", "HKDataType"]

    /// The store ID for a record type: the curated ID when there is one, otherwise the
    /// identifier without its HealthKit prefix in lower camel case
    /// (`HKQuantityTypeIdentifierStepCount` → `stepCount`). Nil for anything else.
    static func metricID(for hkIdentifier: String) -> String? {
        supportedTypes[hkIdentifier] ?? derivedMetricID(for: hkIdentifier)
    }

    static func derivedMetricID(for hkIdentifier: String) -> String? {
        guard let prefix = genericPrefixes.first(where: hkIdentifier.hasPrefix) else { return nil }
        let name = hkIdentifier.dropFirst(prefix.count)
        guard let first = name.first, first.isUppercase, name.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }
        return first.lowercased() + name.dropFirst()
    }

    /// Whether the record's `value` attribute is a category string, not a number.
    static func isCategory(_ hkIdentifier: String) -> Bool {
        categoryTypes.contains(hkIdentifier) || hkIdentifier.hasPrefix("HKCategoryTypeIdentifier")
    }
}
