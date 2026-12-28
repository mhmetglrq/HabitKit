//
//  ScreenshotTests.swift
//  HabitKitUITests
//

import XCTest

// Tasarım incelemesi için ekran görüntüleri. Açık/koyu mod simülatörde ayarlanıp
// bu sınıf iki kez çalıştırılır. Hepsi örnek veriyle, bellek içi store'da.
final class ScreenshotTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ variant: String, largestText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-sample-data", variant]
        if largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return app
    }

    @MainActor
    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func openFirstCard(_ app: XCUIApplication) {
        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.7)).tap()
        XCTAssertTrue(app.buttons["Delete habit"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testHomeAndDetail() {
        let app = launch("3")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        shot("01 Home")

        openFirstCard(app)
        shot("02 Detail")
        app.swipeUp()
        shot("03 Detail scrolled")
    }

    @MainActor
    func testNewHabitForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        app.buttons["Add Habit"].firstMatch.tap()

        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        shot("13 Form empty")
        name.tap()
        name.typeText("Stretching")
        let details = app.textFields["Description, optional"]
        details.tap()
        details.typeText("10 minutes after waking up")
        app.buttons["sun.max.fill"].tap()
        // Klavye tasarımdaki görünümü kapatmasın: kaydırınca kapanıyor.
        app.swipeDown()
        shot("14 Form filled")

        app.buttons["More icons"].tap()
        app.swipeUp()
        app.swipeUp()
        shot("16 Form more icons")
    }

    @MainActor
    func testFiveHabits() {
        let app = launch("5")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        shot("04 Home five habits")
        app.swipeUp()
        app.swipeUp()
        shot("05 Home five habits scrolled")
    }

    @MainActor
    func testLongName() {
        let app = launch("long")
        let name = app.staticTexts["Practice Spanish vocabulary before breakfast"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        app.swipeUp()
        shot("06 Home long name")

        name.tap()
        XCTAssertTrue(app.buttons["Delete habit"].waitForExistence(timeout: 5))
        shot("07 Detail long name")

        app.buttons["Edit"].tap()
        XCTAssertTrue(app.textFields["Name"].waitForExistence(timeout: 5))
        shot("15 Form long name")
    }

    @MainActor
    func testLargestText() {
        let app = launch("long", largestText: true)
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        shot("08 Home largest text")
        app.swipeUp()
        shot("09 Home largest text scrolled")

        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").firstMatch
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.2)).tap()
        XCTAssertTrue(app.staticTexts["Last 12 months"].waitForExistence(timeout: 5) || app.buttons["Edit"].waitForExistence(timeout: 2))
        shot("10 Detail largest text")
        app.swipeUp()
        shot("11 Detail largest text scrolled")
        app.swipeUp()
        app.swipeUp()
        shot("12 Detail largest text bottom")
    }
}
