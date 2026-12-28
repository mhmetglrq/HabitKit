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
    func testAddingHabitShowsCardAndWeekSummary() throws {
        let app = launchApp()
        XCTAssertTrue(app.staticTexts["No habits yet"].waitForExistence(timeout: 5))

        addHabit(named: "Running", in: app)
        XCTAssertTrue(app.staticTexts["0 of 1 done"].exists)

        app.buttons["Mark as done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Completed"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["1 of 1 done"].exists)
        attachScreenshot("List with one completed habit")
    }

    @MainActor
    func testPaywallShowsAtFreeLimit() throws {
        let app = launchApp()
        for name in ["Running", "Reading", "Water"] {
            addHabit(named: name, in: app)
        }

        app.buttons["Add Habit"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Upgrade to Pro"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Upgrade (coming soon)"].isEnabled)
        attachScreenshot("Paywall at free limit")

        app.buttons["Not now"].tap()
        XCTAssertTrue(app.staticTexts["0 of 3 done"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.textFields["Name"].exists)
    }

    @MainActor
    func testDetailOpensFromCardGridAndDeletesWithConfirmation() throws {
        let app = launchApp()
        addHabit(named: "Running", in: app)

        // NEDEN en_US? Uygulama sadece İngilizce yerelleştirildiği için hücre etiketleri
        // İngilizce; test süreci ise simülatörün diliyle (ör. Türkçe) formatlardı.
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
            .formatted(.dateTime.month(.abbreviated).day().year().locale(Locale(identifier: "en_US")))

        // Kartın ortası grid'in üstüne denk geliyor: grid'e dokunmak detayı açmalı.
        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 2))
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).tap()

        let longest = app.otherElements["Longest streak"]
        XCTAssertTrue(longest.waitForExistence(timeout: 5))
        XCTAssertEqual(longest.value as? String, "0")

        // Detaydaki grid'de geçmiş bir güne dokunmak o günü işaretlemeli.
        app.buttons[yesterday].firstMatch.tap()
        XCTAssertEqual(longest.value as? String, "1")
        attachScreenshot("Detail after marking yesterday")

        app.buttons["Delete Habit"].tap()
        let confirm = app.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 2))
        confirm.tap()

        XCTAssertTrue(app.staticTexts["No habits yet"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSuggestionsShowReasonAndAddHabit() throws {
        // -ui-testing ile uygulama sahte öneri servisini kullanıyor; backend gerekmiyor.
        let app = launchApp()
        app.buttons["Get AI Suggestions"].tap()

        let goal = app.textFields.firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 3))
        goal.tap()
        goal.typeText("sleep better")

        app.buttons["Get Suggestions"].tap()
        XCTAssertTrue(app.staticTexts["Light movement after meals helps digestion and sleep."]
            .waitForExistence(timeout: 5))
        attachScreenshot("Suggestions with reasons")

        app.buttons["Add Evening walk"].tap()
        XCTAssertTrue(app.buttons["Added Evening walk"].waitForExistence(timeout: 3))

        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["Evening walk"].waitForExistence(timeout: 5))
    }
}
