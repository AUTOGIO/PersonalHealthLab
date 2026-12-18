// Layer: Importers — HealthKit type identifier to metric registry ID.

import Foundation

nonisolated enum AppleHealthTypeMap {
    /// Maps HealthKit type identifiers from Apple Health XML exports to the
    /// metric registry IDs used by the store. Only types in this map are
    /// imported. Everything else is counted as unsupported and skipped.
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

    static func metricID(for hkIdentifier: String) -> String? {
        supportedTypes[hkIdentifier]
    }

    static func isCategory(_ hkIdentifier: String) -> Bool {
        categoryTypes.contains(hkIdentifier)
    }
}
