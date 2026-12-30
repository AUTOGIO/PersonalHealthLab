import Foundation
import Testing
import XCUIAutomation

@MainActor struct WorkspaceAIReviewUITests {
    @Test func contextualReportOpensFromECGAndCorrelation() throws {
        let app = XCUIApplication()
        for (page,title) in [("ecg","ECG Studio"),("correlation","Correlation Matrix")] {
            app.launchEnvironment = ["PHL_WORKSPACE":page,"PHL_SYNTHETIC_SESSION":"1","PHL_GRAPH_TEST":"1"]
            app.launch()
            let source = app.descendants(matching:.any)["source-"+page].firstMatch
            try #require(source.waitForExistence(timeout:20))
            app.typeKey("a",modifierFlags:[.command,.shift])
            try #require(app.staticTexts["AI Analyst • "+title].firstMatch.waitForExistence(timeout:10))
            #expect(app.buttons["Copy report"].firstMatch.exists)
            #expect(app.buttons["Open ChatGPT"].firstMatch.exists)
            #expect(app.buttons["Open Claude"].firstMatch.exists)
            app.typeKey(.escape,modifierFlags:[])
            app.terminate()
        }
    }
}
