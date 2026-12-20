import Foundation
import Testing
import XCUIAutomation

@MainActor struct ExplanationTests {
    @Test func dashboardExplanations() throws {
        let app = XCUIApplication()
        for page in ["overview","sleep","cardio","correlation","training","respiratory","ecg","therapy","labs","blood"] {
            app.launchEnvironment = ["PHL_WORKSPACE":page,"PHL_SYNTHETIC_SESSION":"1","PHL_GRAPH_TEST":"1"]
            app.launch()
            defer { app.terminate() }
            let button = app.buttons["Explain this graph"].firstMatch
            try #require(button.waitForExistence(timeout:10),"Missing explanation on \(page)")
            button.click()
            let done = app.buttons["Done"].firstMatch
            try #require(done.waitForExistence(timeout:4),"Missing explanation text on \(page)")
            #expect(app.staticTexts["graph-reading"].firstMatch.exists)
            done.click()
            #expect(app.state == .runningForeground)
        }
    }
}
