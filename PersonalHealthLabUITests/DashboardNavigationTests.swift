import Foundation
import Testing
import XCUIAutomation

@MainActor
struct DashboardNavigationTests {
    @Test func workspaceLaunches() throws {
        let app = XCUIApplication()
        app.launchEnvironment["PHL_SYNTHETIC_SESSION"] = "1"
        for key in ["therapy","blood","overview","sleep","cardio","correlation","respiratory","training","ecg","labs","space"] {
            app.launchEnvironment["PHL_WORKSPACE"] = key
            app.launch()
            if key == "blood" {
                try #require(app.windows.firstMatch.waitForExistence(timeout:5))
                if ProcessInfo.processInfo.environment["PHL_VISUAL_QA"] == "1" {
                    try app.windows.firstMatch.screenshot().pngRepresentation.write(to:URL.temporaryDirectory.appending(path:"blood-layout.png"))
                }
                try #require(app.descendants(matching:.any)["blood-title"].firstMatch.waitForExistence(timeout:10))
                try #require(app.buttons["import-report"].firstMatch.exists)
                let save = app.buttons["Save result"].firstMatch
                try #require(save.exists)
                #expect(app.windows.firstMatch.frame.contains(save.frame))
                #expect(!save.isEnabled)
                app.terminate()
                continue
            }
            let header = app.descendants(matching:.any)["source-" + key].firstMatch
            try #require(header.waitForExistence(timeout:20), "Missing dashboard for \(key)")
            if key == "space" {
                // Exercise the marker pass with and without the fitted triangles.
                for mode in ["Wireframe", "Points", "Surface"] {
                    let control = app.radioButtons[mode].firstMatch
                    try #require(control.waitForExistence(timeout:5))
                    control.click()
                    #expect(app.state == .runningForeground)
                }
            }
            if key == "labs" {
                #expect(app.buttons["Open Blood Tests"].firstMatch.exists)
                #expect(app.descendants(matching:.any)["show-fake"].firstMatch.exists)
                app.terminate()
                continue
            }
            if key == "therapy" {
                try #require(app.radioButtons["CPAP CSV"].firstMatch.exists)
                let toggle = app.descendants(matching:.any)["study-fill"].firstMatch
                try #require(toggle.waitForExistence(timeout:5))
                try #require(app.staticTexts["study-mixed"].firstMatch.exists)
                toggle.click()
                try #require(app.staticTexts["study-recorded"].firstMatch.waitForExistence(timeout:5))
                app.radioButtons["7D"].firstMatch.click()
                #expect(app.staticTexts["study-recorded"].firstMatch.exists)
                app.radioButtons["30D"].firstMatch.click()
                toggle.click()
                try #require(app.staticTexts["study-mixed"].firstMatch.waitForExistence(timeout:5))
                app.radioButtons["CPAP CSV"].firstMatch.click()
            }
            let fake = key == "therapy"
            if fake { try #require(app.staticTexts["FAKE preview"].firstMatch.exists) }
            if fake {
                #expect(!app.staticTexts["No shared dates"].firstMatch.exists)
            }
            let source = fake ? "FAKE • RANDOM TEST DATA" : (key == "therapy" ? "CPAP  /  DAILY CSV" : "FAKE  /  SYNTHETIC SESSION")
            #expect(app.staticTexts[source].firstMatch.exists || header.label.contains(source))
            if ProcessInfo.processInfo.environment["PHL_VISUAL_QA"] == "1" {
                let folder = URL.temporaryDirectory.appending(path:"PHLVisualQA")
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                try app.windows.firstMatch.screenshot().pngRepresentation.write(to:folder.appending(path:key+".png"))
            }
            app.terminate()
        }
    }
}

extension DashboardNavigationTests {
    @Test func evidenceControls() throws {
        let app = XCUIApplication()
        app.launchEnvironment["PHL_SYNTHETIC_SESSION"] = "1"
        app.launchEnvironment["PHL_WORKSPACE"] = "sleep"
        app.launch()
        defer { app.terminate() }
        let button = app.buttons["Data quality & analysis"].firstMatch
        try #require(button.waitForExistence(timeout:20))
        button.click()
        #expect(app.staticTexts["20/30 · 67%"].firstMatch.waitForExistence(timeout:5))
        let zone = "Day boundaries • " + TimeZone.current.identifier + " • Sleep uses noon to noon"
        #expect(app.staticTexts[zone].firstMatch.exists)
        for tab in ["Lag & sensitivity","Raw samples","Calendar notes","Coverage"] {
            let control = app.descendants(matching:.any).matching(NSPredicate(format:"label == %@ OR title == %@",tab,tab)).firstMatch
            try #require(control.waitForExistence(timeout:5), "Missing \(tab)")
            control.click()
            #expect(app.state == .runningForeground)
        }
    }
}
