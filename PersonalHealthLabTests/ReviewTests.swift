import Testing
import Foundation
@testable import PersonalHealthLab

struct ReviewTests {
    @Test func rawPercentageKeepsExportFraction() {
        #expect(RecordedQuantity.display(metricID:"oxygenSaturation",raw:"0.97",unit:"%") == "97% (XML fraction 0.97)")
        #expect(RecordedQuantity.display(metricID:"heartRate",raw:"60",unit:"count/min") == "60 count/min")
    }

    @Test func duplicateAndConflictingSleep() throws {
        func row(_ a:Int,_ b:Int,_ stage:String) -> StoreSnapshot.Sample {
            .init(metricID:"sleepAnalysis",value:0,start:Date(timeIntervalSince1970:Double(a*3600)),end:Date(timeIntervalSince1970:Double(b*3600)),category:StoreSnapshot.asleepPrefix+stage)
        }
        let core = row(9,13,"Core")
        let snap = try #require(StoreSnapshot.build(samples:[core,core,row(8,12,"Unspecified"),row(11,12,"Deep")],timeZone:TimeZone(secondsFromGMT:0)!))
        #expect(snap.series["Sleep"]?["1970-01-01"] == 4)
        #expect(snap.series["Core"]?["1970-01-01"] == 2)
        #expect(snap.series["Unspecified"]?["1970-01-01"] == 1)
        #expect(snap.series["Conflict"]?["1970-01-01"] == 1)
        #expect(snap.series["Sleep"]?["1970-01-02"] == 1)
    }

    @Test func lagAndGaps() {
        let days = (0..<8).map { Date(timeIntervalSince1970:Double(86400*$0)) }
        let x = Dictionary(uniqueKeysWithValues:days.enumerated().map { ($0.element,Double($0.offset)) })
        let y = [days[1]:42.0]
        #expect(ReviewMath.pairs(x,y,lag:1).first?.1 == 0)
        #expect(ReviewMath.pairs(x,y,lag:-1).first?.1 == 2)
        #expect(ReviewMath.rolling(x)[days[6]] == 3)
        #expect(ReviewMath.rolling(x.filter { $0.key != days[4] }).isEmpty)
    }

    @Test func intervals() throws {
        #expect(ReviewMath.interval(0.5,n:3) == nil)
        #expect(ReviewMath.interval(1,n:30) == nil)
        let ci = try #require(ReviewMath.interval(0,n:30))
        #expect(abs(ci.upperBound - 0.3603) < 0.001)
        #expect(ci.lowerBound == -ci.upperBound)
    }

    @Test func cpapValidation() throws {
        let text = TherapyFile.header + "\n2025-04-01,7,2,9,4"
        let series = try TherapyFile.parse(text)
        #expect(series["AHI"]?["2025-04-01"] == 2)
        for row in ["2025-04-01,7,3,9,4","2025-02-31,7,3,9,4","2025-04-02,25,3,9,4","2025-04-02,8,nan,9,4","2025-04-02,7"] {
            #expect(throws:Error.self) { try TherapyFile.parse(text+"\n"+row) }
        }
    }

    @Test func peakAlignment() {
        var wave = [Double](repeating:0,count:1536)
        for i in [250,762,1274] { wave[i] = 1 }
        #expect(ReviewMath.peaks(wave) == [250,762,1274])
        #expect(ReviewMath.peaks([]).isEmpty)
    }

    @Test func unitsAndInventory() throws {
        #expect(RecordedQuantity.canonical(metricID:"appleSleepingBreathingDisturbances",originalValue:"4",originalUnit:"kg") == nil)
        let file = URL.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:file) }
        try Data(#"<HealthData><Record type="Other" unit="m"/><Record type="Other" unit="m"/><Record type="HKQuantityTypeIdentifierHeartRate"/></HealthData>"#.utf8).write(to:file)
        #expect(try TypeInventory.read(file) == ["Other · m":2])
    }
}
