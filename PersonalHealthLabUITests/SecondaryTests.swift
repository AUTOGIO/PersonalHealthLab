import Foundation
import Testing
import XCUIAutomation

@MainActor struct SecondaryTests {
    private let overview = ["HRV and Resting HR","AHI and Usage","3D • Sleep × HRV × Resting HR","Heart rate and sleep stages","Sleep","SpO₂","Pulse","Exercise"]
    private let study = ["myAir /100","Usage · hh:mm","Events/h","Pressure · cmH₂O","Mask on/off","Seal /20","Usage /70","Events /5","Mask /5"]
    private func verify(_ app:XCUIApplication,_ page:String,_ titles:[String]) throws {
        for (i,title) in titles.enumerated() {
            let button = app.buttons["explain-" + title].firstMatch
            for _ in 0..<8 {
                if button.exists && button.isHittable { break }
                app.windows.firstMatch.coordinate(withNormalizedOffset:CGVector(dx:0.35,dy:0.72)).scroll(byDeltaX:0,deltaY:-280)
            }
            try #require(button.exists,"Missing \(page) \(title)")
            button.click()
            let reading = app.staticTexts["graph-reading"].firstMatch
            try #require(reading.exists || reading.waitForExistence(timeout:2),"Did not open \(page) \(title)")
            #expect(!reading.frame.isEmpty)
            Thread.sleep(forTimeInterval:0.35)
            let folder = URL.temporaryDirectory.appending(path:"GraphReview")
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try reading.screenshot().pngRepresentation.write(to:folder.appending(path:"\(page)-\(i).png"))
            app.buttons["Done"].firstMatch.click()
        }
    }


    @Test(arguments:["sleep","ecg","overview","labs"]) func secondaryGraphs(_ page:String) throws {
        let app = XCUIApplication()
        let scroll = CGVector(dx:0.38,dy:0.72)
        do {
            app.launchEnvironment = ["PHL_WORKSPACE":page,"PHL_SYNTHETIC_SESSION":"1","PHL_GRAPH_TEST":"1","PHL_SECONDARY":"1"]
            app.launch()
            defer { app.terminate() }
            let window = app.windows.firstMatch
            try #require(window.waitForExistence(timeout:10))
            switch page {
            case "sleep":
                let quality = app.buttons["Data quality & analysis"].firstMatch
                try #require(quality.waitForExistence(timeout:5))
                quality.click()
                let names = ["Body mass","Conflict","Core","Deep","Diastolic","Disturbances","Exercise","HRV","Power","Pulse","REM","Respiration","Resting HR","Sleep","SpO₂","Systolic","Unspecified","VO₂ max"]
                try verify(app,"coverage",names.map { $0+" coverage" })
                window.coordinate(withNormalizedOffset:scroll).scroll(byDeltaX:0,deltaY:3000)
                app.radioButtons["Lag & sensitivity"].firstMatch.click()
                try verify(app,"offset",["Exercise × Sleep"])
            case "ecg":
                window.coordinate(withNormalizedOffset:scroll).scroll(byDeltaX:0,deltaY:-1400)
                let arrow = app.disclosureTriangles.firstMatch
                try #require(arrow.waitForExistence(timeout:4))
                arrow.click()
                try verify(app,"peaks",["Aligned candidate peaks"])
            case "overview":
                try verify(app,"intensity",["Daily intensity"])
                app.descendants(matching:.any)["Terminal"].firstMatch.click()
                try verify(app,"linked",["HRV SDNN","Resting heart rate","Sleep duration, HRV SDNN, resting heart rate"])
            default:
                try verify(app,"preview",(1...23).map { "FAKE marker \($0)" })
            }
        }
    }
}

