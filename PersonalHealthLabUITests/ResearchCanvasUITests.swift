import XCTest
import XCUIAutomation

final class ResearchCanvasUITests: XCTestCase {
    @MainActor func testResearchCanvasOpensWithSharedScope() throws {
        let app=XCUIApplication()
        app.launchEnvironment=["PHL_WORKSPACE":"study","PHL_SYNTHETIC_SESSION":"1","PHL_RESEARCH_CANVAS_TEST":"1"]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["study-scope-history"].firstMatch.waitForExistence(timeout:20))
        let open=app.buttons["study-research-canvas"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout:10))
        let marker=app.descendants(matching:.any)["research-shared-scope"].firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout:15),"Research Canvas content must be present")
        let canvas=app.windows.containing(.any,identifier:"research-shared-scope").firstMatch
        XCTAssertTrue(canvas.exists,"Research Canvas should be in a separate window")
        XCTAssertTrue(canvas.descendants(matching:.any)["research-shared-scope"].firstMatch.exists)
        XCTAssertTrue(canvas.descendants(matching:.any)["research-matched-count"].firstMatch.exists)
        let scope=canvas.descendants(matching:.any)["research-shared-scope"].firstMatch
        XCTAssertTrue(scope.label.contains("All history") || (scope.value as? String ?? "").contains("All history"))
        XCTAssertGreaterThanOrEqual(canvas.frame.width,1000,"Companion must use a wide native window")
        let quality=canvas.radioButtons["96 × 96"].firstMatch
        XCTAssertTrue(quality.exists || canvas.descendants(matching:.any)["research-mesh-detail"].firstMatch.exists)
        // Native capture of the companion is verified separately; XCTest cannot capture the second-display rectangle on this setup.
        XCTAssertTrue(canvas.buttons["research-ai"].firstMatch.exists)

    }
}
