import Foundation
import Testing
@testable import PersonalHealthLab

struct ResearchCanvasTests {
    @Test func scopedPointsAndCoverageNeverInventMeasurements() {
        let snapshot=HealthSnapshot(series:[
            "Sleep":["2026-12-31":99,"2027-01-01":7,"2027-01-02":8],
            "HRV":["2026-12-31":99,"2027-01-01":40],
            "Resting HR":["2026-12-31":99,"2027-01-01":60,"2027-01-02":61]
        ],ecgs:[:])
        let evidence=ResearchCanvasEvidence.build(snapshot:snapshot,scope:.study2027,timeframe:.all,names:["Sleep","HRV","Resting HR"])
        #expect(evidence.matched==1 && evidence.windowDays==2)
        #expect(evidence.axes[0].values.count==2 && evidence.axes[1].values.count==1)
        #expect(evidence.samples==[SIMD3<Float>(7,40,60)])
        #expect(evidence.pairs.allSatisfy { $0.count==1 && $0.coefficient==nil })
        let history=ResearchCanvasEvidence.build(snapshot:snapshot,scope:.history,timeframe:.all,names:["Sleep","HRV","Resting HR"])
        #expect(history.matched==2)
        #expect(ResearchCanvasEvidence.build(snapshot:snapshot,scope:.study2027,timeframe:.all,names:["Sleep","Sleep","HRV"]).isDistinct==false)
    }
    @Test func therapySourcesAreSeparateAndFineMeshDoesNotAddObservations() {
        let original=HealthSnapshot(series:["Sleep":["2027-01-01":6],"HRV":["2027-01-01":43]],ecgs:[:])
        let merged=ResearchCanvasEvidence.merge(original,supplemental:[StudyReview.csvUsage:["2027-01-01":4],StudyReview.myAirUsage:["2027-01-01":5]])
        #expect(original.series[StudyReview.csvUsage]==nil)
        #expect(merged.series[StudyReview.csvUsage]?["2027-01-01"]==4 && merged.series[StudyReview.myAirUsage]?["2027-01-01"]==5)
        let result=ResearchCanvasEvidence.build(snapshot:merged,scope:.study2027,timeframe:.all,names:["Sleep",StudyReview.myAirUsage,"HRV"])
        #expect(result.samples==[SIMD3<Float>(6,5,43)])
        let points:[SIMD3<Float>]=[[0,0,0],[1,0,0.7],[0,1,1]]
        #expect(SurfaceFit.mesh(points,resolution:95).count==95*95*6)
        #expect(points.count==3)
    }
}
