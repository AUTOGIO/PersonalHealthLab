import CoreGraphics
import Foundation
import Testing
@testable import PersonalHealthLab

@MainActor struct ExplorerGeometryTests {
    @Test func boundaryBinsAndLinkedPicking() {
        let points:[SIMD3<Float>] = [[0,0,0],[1,1,1],[1,1,0]]
        #expect(ExplorerData.density(points,bins:2) == [1,0,0,2])
        for yaw in [0.0,0.68,-Double.pi/2] {
            let view = ExplorerProjection(size:CGSize(width:800,height:490),yaw:yaw,tilt:0.52,scale:1.37)
            for (index,p) in points.enumerated() {
                #expect(view.nearest(view.position(p),points) == index)
            }
            #expect(view.nearest(.zero,points) == nil)
        }
    }

    @Test func matchedDescription() {
        let days = (0..<5).map { Date(timeIntervalSince1970:Double($0)*86400) }
        let samples = (0..<5).map { SIMD3<Float>(Float($0),2,4) }
        let data = ExplorerData(names:["Sleep","HRV","Resting HR"],days:days,samples:samples,baseline:nil,fake:true)
        #expect(data.explanation.contains("FAKE"))
        #expect(data.explanation.contains("5 matched days"))
        #expect(data.explanation.contains("last vs first 2 matched days +3"))
        #expect(data.label(1).contains("HRV 2 ms"))
    }
}
