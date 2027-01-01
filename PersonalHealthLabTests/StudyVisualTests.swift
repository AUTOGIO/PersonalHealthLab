// Synthetic-only visual QA. Attach rendered previews to the Xcode test result.
import AppKit
import SwiftUI
import XCTest
@testable import PersonalHealthLab

final class StudyVisualTests: XCTestCase {
    @MainActor func testStudyHomeSyntheticRender() throws {
        let keys = (1...12).map { String(format:"2027-01-%02d",$0) }
        let sleep = Dictionary(uniqueKeysWithValues:keys.enumerated().map { ($0.element,6.6+Double($0.offset%5)*0.3) })
        let resting = Dictionary(uniqueKeysWithValues:keys.enumerated().map { ($0.element,Double(61+$0.offset%4)) })
        let hrv = Dictionary(uniqueKeysWithValues:keys.enumerated().filter { $0.offset != 4 }.map { ($0.element,Double(43+$0.offset%5)) })
        let exercise = Dictionary(uniqueKeysWithValues:keys.enumerated().map { ($0.element,Double(20+$0.offset%4*9)) })
        let sample = HealthSnapshot(series:["Sleep":sleep,"Resting HR":resting,"HRV":hrv,"Exercise":exercise],ecgs:[:])
        for (name,snapshot) in [("Synthetic data",sample),("Empty study",HealthSnapshot(series:[:],ecgs:[:]))] {
            let screen = StudyDashboard(snapshot:snapshot,scope:.constant(.study2027),timeframe:.thirtyDays,feedStatus:"FAKE · synthetic preview",renderWithoutScroll:true)
                .environment(AppState()).defaultAppStorage(TestSession.preferences)
                .preferredColorScheme(.dark).frame(width:1440)
            let renderer = ImageRenderer(content:screen)
            let image = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(image.width,1440)
            XCTAssertGreaterThan(image.height,900)
            let png = try XCTUnwrap(NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]))
            let attachment = XCTAttachment(data:png,uniformTypeIdentifier:"public.png")
            attachment.name = "Study dashboard — "+name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
