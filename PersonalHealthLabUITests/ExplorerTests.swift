import Foundation
import Testing
import XCUIAutomation

@MainActor struct ExplorerTests {
    @Test func inspectLandscape() async throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["PHL_SYNTHETIC_SESSION":"1","PHL_WORKSPACE":"space"]
        app.launch()
        defer { app.terminate() }
        let explain = app.buttons["Explain this graph"].firstMatch
        try #require(explain.waitForExistence(timeout:15))
        app.activate()
        explain.click()
        try #require(app.buttons["Done"].firstMatch.waitForExistence(timeout:4))
        app.buttons["Done"].firstMatch.click()
        #expect(app.staticTexts.matching(NSPredicate(format:"value CONTAINS %@", "FAKE")).count > 0)
        for name in ["Top","Front","Side","Isometric"] {
            app.buttons[name].firstMatch.click()
        }
        for name in ["Density","Baseline"] {
            let toggle = app.checkBoxes[name].firstMatch
            try #require(toggle.exists)
            toggle.click()
            #expect(toggle.value as? Int == 1)
        }
        app.buttons["Play"].firstMatch.click()
        try #require(app.buttons["Pause"].firstMatch.waitForExistence(timeout:3))
        try await Task.sleep(for:.seconds(2))
        app.buttons["Pause"].firstMatch.click()
        #expect(app.buttons["Play"].firstMatch.exists)
        app.buttons["Reset"].firstMatch.click()
        #expect(app.state == .runningForeground)
    }
}
