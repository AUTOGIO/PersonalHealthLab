import Foundation
import SwiftData
import Testing
@testable import PersonalHealthLab

@MainActor struct TrackATests {
    @Test func meshClampsAndTracksNearestHorizontalSample() throws {
        for z:Float in [-2,3] {
            let samples:[SIMD3<Float>] = [[0,0,z],[0.5,0,z],[0,0.5,z]]
            let mesh = SurfaceFit.mesh(samples)
            #expect(mesh.count == 47*47*6)
            #expect(mesh.allSatisfy { $0.z == (z < 0 ? 0 : 1) })
            #expect(mesh.first?.w == 0)
            #expect(mesh.last?.w == 1.25)
            #expect(mesh.allSatisfy { v in
                let d = samples.map { p in
                    let x = p.x-v.x, y = p.y-v.y
                    return x*x+y*y
                }.min()!
                return abs(v.w-d) < 0.00001
            })
        }
    }

    @Test func nearestWholeCoverage() {
        #expect(StoreSnapshot.coveragePercent(observed:2,days:3) == 67)
        #expect(StoreSnapshot.coveragePercent(observed:1,days:8) == 13)
        #expect(StoreSnapshot.coveragePercent(observed:1,days:3) == 33)
        #expect(StoreSnapshot.coveragePercent(observed:0,days:0) == 0)
    }

    @Test func temporarySessionAndZone() throws {
        let empty = try TestSession.make()
        #expect(try empty.mainContext.fetchCount(FetchDescriptor<HealthObservation>()) == 0)
        let seeded = try TestSession.make(seeded:true)
        let zone = try #require(TimeZone(identifier:"America/Fortaleza"))
        let snapshot = try #require(try StoreSnapshot.build(container:seeded,timeZone:zone))
        #expect(snapshot.series["HRV"]?.count == 30)
        #expect(snapshot.dayZone == zone.identifier)
        #expect(DailyTable.make(snapshot).hasPrefix("Date (America/Fortaleza)"))
    }

    @Test func notesAndIntervalsSurviveReopening() throws {
        let name = "TrackA-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName:name))
        defer { defaults.removePersistentDomain(forName:name) }
        let date = SyntheticCalendar.anchor
        let note = ReviewText.note(date)
        let interval = ReviewText.interval("synthetic","u",date)
        #expect(ReviewText.storageKey == "review-text-v1")
        func save(_ key:String,_ value:String) throws {
            let old = defaults.data(forKey:ReviewText.storageKey) ?? Data()
            defaults.set(try ReviewText.updated(old,key:key,text:value),forKey:ReviewText.storageKey)
        }
        try save(note,"Synthetic travel")
        try save(interval,"Sample interval")
        func reload() throws -> [String:String] {
            let bytes = try #require(UserDefaults(suiteName:name)?.data(forKey:"review-text-v1"))
            return ReviewText.read(bytes)
        }
        #expect(try reload() == [note:"Synthetic travel",interval:"Sample interval"])
        try save(note,"")
        #expect(try reload() == [interval:"Sample interval"])
    }

    @Test func syntheticStoreFolderRestoresFromBackup() throws {
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let source = root.appending(path:"source")
        let backup = root.appending(path:"backup")
        let restored = root.appending(path:"restored")
        let fm = FileManager.default
        try fm.createDirectory(at:source,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }
        func open(_ folder:URL) throws -> ModelContainer {
            let schema = Schema(versionedSchema:HealthLabSchemaV1.self)
            let config = ModelConfiguration(schema:schema,url:folder.appending(path:"test.store"),cloudKitDatabase:.none)
            return try ModelContainer(for:schema,migrationPlan:HealthLabMigrationPlan.self,configurations:[config])
        }
        let date = SyntheticCalendar.anchor
        do {
            let container = try open(source)
            container.mainContext.insert(LabResult(analyte:"backup-fixture",value:0,unit:"u",collectedAt:date,dataStatus:.recordedZero))
            container.mainContext.insert(TherapySession(nightDate:date,usageMinutes:120,entryMethod:.manual,verifiedByUser:true,dataStatus:.verified))
            try container.mainContext.save()
        }
        try fm.copyItem(at:source,to:backup)
        try fm.copyItem(at:backup,to:restored)
        let container = try open(restored)
        let lab = try #require(try container.mainContext.fetch(FetchDescriptor<LabResult>()).first)
        let therapy = try #require(try container.mainContext.fetch(FetchDescriptor<TherapySession>()).first)
        #expect(lab.analyte == "backup-fixture" && lab.value == 0 && lab.dataStatus == .recordedZero)
        #expect(lab.collectedAt == date && therapy.nightDate == date)
        #expect(therapy.usageMinutes == 120 && therapy.pressureCmH2O == nil)
    }

    @Test func modelsSurviveReopening() throws {
        let folder = URL.temporaryDirectory.appending(path:UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:folder) }
        func open() throws -> ModelContainer {
            let schema = Schema(versionedSchema:HealthLabSchemaV1.self)
            let config = ModelConfiguration(schema:schema,url:folder.appending(path:"test.store"),cloudKitDatabase:.none)
            return try ModelContainer(for:schema,migrationPlan:HealthLabMigrationPlan.self,configurations:[config])
        }
        let date = SyntheticCalendar.anchor
        do {
            let container = try open()
            container.mainContext.insert(LabResult(analyte:"fixture",value:0,unit:"u",collectedAt:date,dataStatus:.recordedZero))
            container.mainContext.insert(TherapySession(nightDate:date,usageMinutes:120,maskOnOffCount:2,entryMethod:.manual,verifiedByUser:true,dataStatus:.verified))
            try container.mainContext.save()
        }
        let reopened = try open()
        let lab = try #require(try reopened.mainContext.fetch(FetchDescriptor<LabResult>()).first)
        #expect(lab.analyte == "fixture" && lab.value == 0 && lab.unit == "u")
        #expect(lab.collectedAt == date && lab.dataStatus == .recordedZero)
        let session = try #require(try reopened.mainContext.fetch(FetchDescriptor<TherapySession>()).first)
        #expect(session.nightDate == date && session.usageMinutes == 120 && session.maskOnOffCount == 2)
        #expect(session.verifiedByUser && session.entryMethod == .manual && session.dataStatus == .verified)
        #expect(session.pressureCmH2O == nil)
    }
}
