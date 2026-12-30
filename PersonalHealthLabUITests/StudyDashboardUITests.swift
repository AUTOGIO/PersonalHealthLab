import Foundation
import Testing
import XCUIAutomation

@MainActor struct StudyDashboardUITests {
    @Test func studyScopeAndAIHandoffAreExplicit() throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["PHL_WORKSPACE":"study","PHL_SYNTHETIC_SESSION":"1"]
        app.launch()
        defer { app.terminate() }
        let study = app.buttons["study-scope-2027"].firstMatch
        let history = app.buttons["study-scope-history"].firstMatch
        let ai = app.buttons["study-ai-hero"].firstMatch
        try #require(study.waitForExistence(timeout:20))
        study.click()
        try #require(app.staticTexts["Your 2027 study is ready"].firstMatch.waitForExistence(timeout:10))
        #expect(!ai.isEnabled)
        history.click()
        for _ in 0..<15 {
            if ai.isEnabled { break }
            Thread.sleep(forTimeInterval:0.5)
        }
        try #require(ai.isEnabled)
        ai.click()
        try #require(app.buttons["Copy report"].firstMatch.waitForExistence(timeout:10))
        #expect(app.buttons["Open ChatGPT"].firstMatch.exists)
        #expect(app.buttons["Open Claude"].firstMatch.exists)
        app.buttons["Done"].firstMatch.click()
    }
}
