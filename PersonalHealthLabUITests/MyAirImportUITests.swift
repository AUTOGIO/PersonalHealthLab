import Foundation
import Testing
import XCUIAutomation

@MainActor struct MyAirImportUITests {
    @Test func importButtonOpensThePicturePicker() throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["PHL_SYNTHETIC_SESSION":"1","PHL_WORKSPACE":"therapy"]
        app.launch()
        defer { app.terminate() }
        let button = app.buttons["import-myair"].firstMatch
        try #require(button.waitForExistence(timeout:20))
        #expect(app.windows.firstMatch.frame.contains(button.frame))
        button.click()
        let cancel = app.buttons["Cancel"].firstMatch
        try #require(cancel.waitForExistence(timeout:10),"The file picker did not open")
        app.typeKey(.escape,modifierFlags:[]) // The panel can extend past the screen edge, where Cancel is not clickable.
        #expect(cancel.waitForNonExistence(timeout:5))
    }
}
