import Foundation
import SwiftData

/// Both Start empty test session and automated navigation use this container factory.
@MainActor enum TestSession {
    static let navigation = ProcessInfo.processInfo.environment["PHL_SYNTHETIC_SESSION"] == "1"
    static var isolated: Bool {
        navigation || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil ||
        Bundle.allBundles.contains { $0.bundleURL.lastPathComponent == "PersonalHealthLabTests.xctest" }
    }
    static let preferences = isolated ? UserDefaults(suiteName:"PHL-Test-" + UUID().uuidString)! : .standard

    static func make(seeded: Bool = false) throws -> ModelContainer {
        let container = try HealthLabStore.makeContainer(inMemory:true)
        guard seeded else { return container }
        let context = container.mainContext
        let catalog = SyntheticFixtures.catalog(seed:SyntheticFixtures.demoSeed)
        for night in catalog.nights.suffix(30) {
            let end = Calendar.current.startOfDay(for:night.nightDate).addingTimeInterval(8*3600)
            func insert(_ metric:String,_ value:Double,_ unit:String, sleep:Bool = false) {
                let start = sleep ? end.addingTimeInterval(-3600*night.sleepDurationHours) : end
                context.insert(HealthObservation(metricID:metric,originalValue:String(unit == "%" ? value/100 : value),
                    originalUnit:unit,value:value,unit:unit,start:start,end:end,creationDate:end,
                    sourceName:"SyntheticFixtures",sourceVersion:"1",sourceRecordIdentifier:"\(metric)-\(night.index)",
                    deviceName:"FAKE",dataStatus:.verified,categoryValue:sleep ? StoreSnapshot.asleepPrefix+"Core" : nil))
            }
            insert("heartRateVariabilitySDNN",night.hrvSDNNMilliseconds,"ms")
            insert("restingHeartRate",night.restingHeartRateBPM,"count/min")
            insert("heartRate",night.restingHeartRateBPM+10,"count/min")
            insert("oxygenSaturation",night.oxygenSaturationPercent,"%")
            insert("respiratoryRate",night.respiratoryRateBreathsPerMinute,"count/min")
            // Include partial coverage so the UI exercises rounding (20/30).
            if night.index % 3 != 0 {
                insert("appleExerciseTime",Double(night.index % 40),"min")
            }
            insert("sleepAnalysis",0,"",sleep:true)
        }
        if navigation && ProcessInfo.processInfo.environment["PHL_GRAPH_TEST"] == "1" {
            for i in 1...3 {
                context.insert(LabResult(analyte:"00000001|FAKE sample",value:Double(i),unit:"demo",
                    collectedAt:Date(timeIntervalSince1970:Double(i)*86400),dataStatus:.unverifiedEntry))
            }
        }
        try context.save()
        return container
    }
}
