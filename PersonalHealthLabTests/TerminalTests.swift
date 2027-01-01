import Testing
@testable import PersonalHealthLab

@MainActor
struct TerminalTests {
    @Test func pearsonKnownAnswers() {
        let a = [1.0,2,3,4]
        #expect(abs((HealthStatistics.pearson(a,a) ?? 0)-1) < 1e-10)
        #expect(abs((HealthStatistics.pearson(a,Array(a.reversed())) ?? 0)+1) < 1e-10)
        #expect(HealthStatistics.pearson(a,[2,2,2,2]) == nil)
        #expect(HealthStatistics.pearson([1,2],[2,3]) == nil)
        // Textbook pair: r = 3 / sqrt(15) = 0.774596669...
        #expect(abs((HealthStatistics.pearson([1,2,3,4,5],[2,4,5,4,5]) ?? 0)-0.7745966692414834) < 1e-12)
    }
    @Test func pearsonAlignsSharedDaysOnly() {
        let x = [1:1.0, 2:2, 3:3, 4:4, 5:5, 9:100]
        let y = [1:2.0, 2:4, 3:5, 4:4, 5:5, 7:-50]
        let pairing = HealthStatistics.pearson(x,y)
        #expect(pairing.sharedDays == 5)
        #expect(abs((pairing.r ?? 0)-0.7745966692414834) < 1e-12)
        #expect(HealthStatistics.pearson([1:1.0,2:2],[1:1.0,2:2]) == .init(r:nil,sharedDays:2))
    }
    @Test func summaryKnownAnswers() throws {
        let s = try #require(HealthStatistics.summary([2,4,4,4,5,5,7,9]))
        #expect(s.count == 8)
        #expect(s.mean == 5)
        #expect(abs((s.standardDeviation ?? 0)-(32.0/7).squareRoot()) < 1e-12)
        #expect(s.minimum == 2 && s.maximum == 9)
        #expect(HealthStatistics.summary([3])?.standardDeviation == nil)
        #expect(HealthStatistics.summary([]) == nil)
        #expect(HealthStatistics.summary([.nan,1,3])?.mean == 2)
    }
    @Test func baselineUsesTrailingWindowOnly() throws {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = TimeZone(identifier:"UTC")!
        let day0 = Date(timeIntervalSince1970:1_767_225_600)
        func day(_ n:Int) -> Date { calendar.date(byAdding:.day,value:n,to:day0)! }
        var series = [Date:Double]()
        for n in 0..<40 { series[day(n)] = Double(n) }
        // Before day 30 with a 7-day window: days 23...29, mean 26.
        let base = try #require(HealthStatistics.baseline(series,before:day(30),windowDays:7,calendar:calendar))
        #expect(base.count == 7)
        #expect(base.mean == 26)
        #expect(HealthStatistics.baseline(series,before:day(0),windowDays:7,calendar:calendar) == nil)
    }
    @Test func demoSeriesAreIsolated() {
        #expect(Set(HealthSnapshot.examples.keys) == Set(["Usage","AHI","Pressure","Leak","Glucose","LDL","Ferritin","HbA1c"]))
        #expect(HealthSnapshot.examples.values.allSatisfy { $0.count == 90 && $0.allSatisfy(\.isFinite) })
        #expect(HealthSnapshot.previews.values.allSatisfy { $0.count == 90 && $0.allSatisfy(\.isFinite) })
    }
}

import Foundation
extension TerminalTests {
    @Test func metalPipeline() throws {
        _ = try SurfaceGPU()
        let points:[SIMD3<Float>] = [[1,2,3],[2,3,4],[4,3,6]]
        let mesh = SurfaceFit.mesh(SurfaceFit.normalize(points),resolution:8)
        #expect(mesh.count == 384)
        #expect(mesh.allSatisfy { (0...1).contains($0.z) })
        #expect(SurfaceFit.mesh([]).isEmpty)
    }
    @Test func exportFolderFindsExportsAndFingerprintChanges() throws {
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let folder = root.appending(path:"apple_health_export_test")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let xml = folder.appending(path:"export.xml")
        try "<HealthData></HealthData>".write(to:xml,atomically:true,encoding:.utf8)
        #expect(try ExportFolder.exports(root).map(\.lastPathComponent) == ["export.xml"])
        let before = try ExportFolder.fingerprint(xml)
        try "<HealthData> </HealthData>".write(to:xml,atomically:true,encoding:.utf8)
        #expect(try ExportFolder.fingerprint(xml) != before)
    }
    @Test func storeSnapshotDailyValues() {
        let utc = TimeZone(identifier:"UTC")!
        func at(_ day:Int,_ hour:Int,_ minute:Int = 0) -> Date {
            Date(timeIntervalSince1970: 1_767_225_600 + Double(day*86_400 + hour*3_600 + minute*60)) // 2026-01-01 00:00 UTC
        }
        let samples:[StoreSnapshot.Sample] = [
            .init(metricID:"heartRate",value:60,start:at(0,8),end:at(0,8)),
            .init(metricID:"heartRate",value:70,start:at(0,8,30),end:at(0,8,30)),
            .init(metricID:"appleExerciseTime",value:10,start:at(0,9),end:at(0,9)),
            .init(metricID:"appleExerciseTime",value:15,start:at(0,18),end:at(0,18)),
            .init(metricID:"oxygenSaturation",value:97,start:at(1,1),end:at(1,1)),
            .init(metricID:"stepCount",value:1000,start:at(0,9),end:at(0,9)),
            // Night ending on day 1: 23:00–03:00 core, 02:00–06:00 REM overlaps one hour.
            .init(metricID:"sleepAnalysis",value:4,start:at(0,23),end:at(1,3),category:"HKCategoryValueSleepAnalysisAsleepCore"),
            .init(metricID:"sleepAnalysis",value:4,start:at(1,2),end:at(1,6),category:"HKCategoryValueSleepAnalysisAsleepREM"),
            .init(metricID:"sleepAnalysis",value:1,start:at(1,6),end:at(1,7),category:"HKCategoryValueSleepAnalysisAwake"),
        ]
        let snapshot = StoreSnapshot.build(samples:samples,timeZone:utc)
        #expect(snapshot?.series["Pulse"]?["2026-01-01"] == 65)
        #expect(snapshot?.series["Exercise"]?["2026-01-01"] == 25)
        #expect(snapshot?.series["SpO₂"]?["2026-01-02"] == 97)
        #expect(snapshot?.series["Sleep"]?["2026-01-02"] == 7)
        #expect(snapshot?.series["Core"]?["2026-01-02"] == 3)
        #expect(snapshot?.series["REM"]?["2026-01-02"] == 3)
        #expect(snapshot?.series["Conflict"]?["2026-01-02"] == 1)
        #expect(snapshot?.hourlyPulse?["2026-01-01 08"] == 65)
        #expect(snapshot?.sleepStages?["2026-01-02 04"] == "REM")
        #expect(StoreSnapshot.build(samples:[],timeZone:utc) == nil)
    }
    @Test func storeSnapshotReadsImportedStore() async throws {
        let container = try HealthLabStore.makeContainer(inMemory:true)
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        let xml = root.appending(path:"export.xml")
        let record = #"<Record type="HKQuantityTypeIdentifierHeartRate" sourceName="FAKE" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="60"/>"#
        try "<HealthData>\(record)\(record)</HealthData>".write(to:xml,atomically:true,encoding:.utf8)
        let result = await AppleHealthXMLImporter(modelContainer:container).importFile(url:xml,progressHandler:{ _ in })
        #expect(result.status == .completed)
        #expect(result.duplicateCount == 1)
        let snapshot = try StoreSnapshot.build(container:container,timeZone:TimeZone(identifier:"UTC")!)
        #expect(snapshot?.series["Pulse"] == ["2026-01-01":60])
    }
}

import SwiftData
extension TerminalTests {
    @Test func temporaryStoresAreIndependent() throws {
        let first = try HealthLabStore.makeContainer(inMemory:true)
        let second = try HealthLabStore.makeContainer(inMemory:true)
        #expect(first !== second)
        #expect(first.configurations.allSatisfy { $0.isStoredInMemoryOnly })
        #expect(try second.mainContext.fetchCount(FetchDescriptor<ImportBatch>()) == 0)
        #expect(!StoreViewportData.hasImportedData(container:second))
    }
}

extension TerminalTests {
    @Test func guideExampleFromZero() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- FAKE DATA ONLY. For the temporary import session. -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-04 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="FAKE Demo Watch" sourceVersion="1" device="Synthetic" unit="ms" creationDate="2026-01-01 12:00:00 +0000" startDate="2026-01-01 12:00:00 +0000" endDate="2026-01-01 12:00:00 +0000" value="44"/>
          <Record type="HKQuantityTypeIdentifierRestingHeartRate" sourceName="FAKE Demo Watch" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 12:00:00 +0000" startDate="2026-01-01 12:00:00 +0000" endDate="2026-01-01 12:00:00 +0000" value="64"/>
          <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="FAKE Demo Watch" sourceVersion="1" device="Synthetic" unit="ms" creationDate="2026-01-02 12:00:00 +0000" startDate="2026-01-02 12:00:00 +0000" endDate="2026-01-02 12:00:00 +0000" value="50"/>
          <Record type="HKQuantityTypeIdentifierRestingHeartRate" sourceName="FAKE Demo Watch" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-02 12:00:00 +0000" startDate="2026-01-02 12:00:00 +0000" endDate="2026-01-02 12:00:00 +0000" value="61"/>
          <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="FAKE Demo Watch" sourceVersion="1" device="Synthetic" unit="ms" creationDate="2026-01-03 12:00:00 +0000" startDate="2026-01-03 12:00:00 +0000" endDate="2026-01-03 12:00:00 +0000" value="46"/>
          <Record type="HKQuantityTypeIdentifierRestingHeartRate" sourceName="FAKE Demo Watch" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-03 12:00:00 +0000" startDate="2026-01-03 12:00:00 +0000" endDate="2026-01-03 12:00:00 +0000" value="63"/>
        </HealthData>
        """
        let url = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString+".xml")
        try xml.write(to:url,atomically:true,encoding:.utf8)
        defer { try? FileManager.default.removeItem(at:url) }
        let first = try HealthLabStore.makeContainer(inMemory:true)
        let a = await SyncTestImport.run(url:url,container:first)
        let b = await SyncTestImport.run(url:url,container:first)
        #expect(a.recordsImported == 6 && a.duplicateCount == 0)
        #expect(b.recordsImported == 0 && b.duplicateCount == 6)
        #expect(StoreViewportData.hasImportedData(container:first))
        let fresh = try HealthLabStore.makeContainer(inMemory:true)
        let c = await SyncTestImport.run(url:url,container:fresh)
        #expect(c.recordsImported == 6 && c.duplicateCount == 0)
    }
}

extension TerminalTests {
    @Test func manualLabNumbers() {
        #expect(LabOrder.number("4,25") == 4.25)
        #expect(LabOrder.number("0") == 0)
        #expect(LabOrder.number("<3") == nil)
        #expect(LabOrder.number("") == nil)
    }
}

extension TerminalTests {
    @Test func savedLabSeriesReplaceOnlyMatchingPreviews() throws {
        let order = ["12345678 Example","87654321 Other"]
        let empty = BiomarkerSeries.build([],order:order)
        #expect(empty.count == 2 && empty.allSatisfy(\.fake))
        let db = try HealthLabStore.makeContainer(inMemory:true)
        let draft = LabDraft(page:0,evidence:"Synthetic",test:order[0],value:"5,2",unit:"mmol/L",date:"01/02/2025",checked:true)
        try LabBatch.save([draft],tests:order,container:db)
        let rows = try db.mainContext.fetch(FetchDescriptor<LabResult>())
        let first = BiomarkerSeries.build(rows,order:order)
        #expect(first.count == 2 && first.last?.fake == true)
        #expect(first.first?.fake == false && first.first?.points.map(\.value) == [5.2])
        let extra = LabResult(analyte:draft.analyte,value:0,unit:"mg/dL",collectedAt:.now,dataStatus:.recordedZero)
        let mixed = BiomarkerSeries.build(rows+[extra],order:order)
        #expect(mixed.filter { !$0.fake }.count == 2)
        #expect(mixed.first { $0.id.unit == "mg/dL" }?.points.first?.value == 0)
    }
}

import SwiftUI
extension TerminalTests {
    @Test func labDashboardRendersWithSyntheticSavedResult() throws {
        let container = try HealthLabStore.makeContainer(inMemory:true)
        let row = LabResult(analyte:"12345678|Synthetic marker",value:2.5,unit:"example",collectedAt:.now,dataStatus:.unverifiedEntry)
        container.mainContext.insert(row)
        try container.mainContext.save()
        let screen = BiomarkerDashboard().environment(AppState()).modelContainer(container).frame(width:1080,height:720)
        let image = ImageRenderer(content:screen).cgImage
        #expect(image?.width == 1080)
        #expect(image?.height == 720)
    }
}

import AppKit
import Metal

extension TerminalTests {
    @Test func chartPresentationResources() {
        #expect(NSImage(named: "DashboardLogo") != nil)
        #expect(Set(PlotTheme.allCases.map(\.rgb)).count == 5)
        #expect(ChartGuide.metric("HRV").contains("ms"))
        #expect(ChartGuide.metric("Respiration").contains("breaths/min"))
        if MTLCreateSystemDefaultDevice() != nil {
            #expect(SurfaceGPU.shared != nil)
        }
    }
}

extension TerminalTests {
    @Test func metricSourcesRespectDayAndRecorder() throws {
        let d = Date(timeIntervalSince1970: 0)
        func sample(_ source: String, _ device: String, _ day: Int) -> StoreSnapshot.Sample {
            let t = d.addingTimeInterval(Double(day)*86400)
            return .init(metricID:"oxygenSaturation", value:98, start:t, end:t, category:nil, source:source, device:device)
        }
        let watch = sample("Watch app", "<HKDevice name:Watch, manufacturer:Apple Inc., identifier:secret>", 0)
        let result = try #require(StoreSnapshot.build(samples:[watch,watch,sample("Sensor","",0),sample("Later","",1)], timeZone:TimeZone(secondsFromGMT:0)!))
        let label = result.provenance("SpO₂",days:["1970-01-01"])
        #expect(label.contains("Apple Watch"))
        #expect(label.contains("Sensor"))
        #expect(!label.contains("Later"))
        #expect(!label.contains("secret"))
        #expect(result.origins?["SpO₂"]?["1970-01-01"]?.count == 2)
        #expect(MetricOrigin.label("", "") == "Unknown recorder")
    }
}

extension TerminalTests {
    @Test func hoverLabelsMaskEmailAddresses() {
        let result = MetricOrigin.label("sample@example.org’s iPhone", "<HKDevice name:Watch, manufacturer:Apple Inc., identifier:x>")
        #expect(!result.contains("@"))
        #expect(!result.contains("sample"))
        #expect(result.contains("Apple Watch"))
        #expect(result.contains("iPhone"))
        #expect(!MetricOrigin.label("Sensor", "name:test@example.org, identifier:abc").contains("@"))
    }
}
