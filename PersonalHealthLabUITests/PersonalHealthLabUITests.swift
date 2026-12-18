//
//  PersonalHealthLabUITests.swift
//  PersonalHealthLabUITests
//
//  Created by eduardo giovannini  on 12/17/26.
//

import Testing
import XCUIAutomation

@MainActor
struct PersonalHealthLabUITests {
    let app = XCUIApplication()

    init() {
        // UI tests must launch the application that they test.
        app.launchEnvironment["PHL_WORKSPACE"] = "overview"
        app.launch()
    }

    @Test func example() {
        // Use APIs like `#expect(...)` to check expected conditions.

        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation

        // Swift Testing Documentation
        // https://developer.apple.com/documentation/testing
    }

}
