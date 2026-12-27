//
//  HabitKitUITests.swift
//  HabitKitUITests
//
//  Created by Mehmet Güler on 12.11.2026.
//

import XCTest

final class HabitKitUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        return app
    }

    @MainActor
    private func addHabit(named name: String, in app: XCUIApplication) {
        app.buttons["Add Habit"].firstMatch.tap()
        let nameField = app.textFields["Name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText(name)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testAddingHabitShowsCardAndLifeGrid() throws {
        let app = launchApp()
        XCTAssertTrue(app.staticTexts["No habits yet"].waitForExistence(timeout: 5))

        addHabit(named: "Running", in: app)
        XCTAssertTrue(app.staticTexts["Life Grid"].exists)

        app.buttons["Mark as done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Completed"].waitForExistence(timeout: 2))
        attachScreenshot("List with one completed habit")
    }

    @MainActor
    func testAddIsDisabledAtFreeLimit() throws {
        let app = launchApp()
        for name in ["Running", "Reading", "Water"] {
            addHabit(named: name, in: app)
        }

        XCTAssertFalse(app.navigationBars.buttons["Add Habit"].isEnabled)
        attachScreenshot("Free limit reached")
    }
}
