//
//  HabitKitUITests.swift
//  HabitKitUITests
//
//  Created by Mehmet Güler on 12.11.2026.
//

import XCTest

private enum StoreKitIDs {
    static let yearly = "com.nevereverstudio.HabitKit.pro.yearly"
    static let lifetime = "com.nevereverstudio.HabitKit.pro.lifetime"
}

final class HabitKitUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"] + extraArguments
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
    func testAddingHabitShowsCardAndKilim() throws {
        let app = launchApp()
        XCTAssertTrue(app.staticTexts["No habits yet"].waitForExistence(timeout: 5))

        addHabit(named: "Running", in: app)
        let kilim = kilimCard(in: app)
        XCTAssertTrue(kilim.waitForExistence(timeout: 5))
        XCTAssertTrue(kilimValue(kilim).hasPrefix("0 of 1 woven today"))

        app.buttons["Mark as done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Completed"].waitForExistence(timeout: 2))
        XCTAssertTrue(kilimValue(kilim).hasPrefix("1 of 1 woven today"))
        attachScreenshot("List with one completed habit")
    }

    @MainActor
    private func kilimCard(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "KilimCard").firstMatch
    }

    @MainActor
    private func kilimValue(_ card: XCUIElement) -> String {
        card.value as? String ?? ""
    }

    /// "… 24 of 63 squares …" içindeki dokunan kare sayısı.
    @MainActor
    private func wovenSquares(_ card: XCUIElement) -> Int? {
        let value = kilimValue(card)
        guard let range = value.range(of: #"(\d+) of 63 squares"#, options: .regularExpression) else { return nil }
        return Int(value[range].split(separator: " ")[0])
    }

    @MainActor
    func testKilimCountStaysRightWithRapidTaps() throws {
        // Perşembe: Running ve Reading yapılmış, Water değil → bugünün satırı 6 kare.
        let app = launchApp(extraArguments: ["-ui-testing-sample-data", "3", "-ui-testing-today", "2026-12-31"])
        let kilim = kilimCard(in: app)
        XCTAssertTrue(kilim.waitForExistence(timeout: 5))
        let start = try XCTUnwrap(wovenSquares(kilim))
        XCTAssertTrue(kilimValue(kilim).hasPrefix("2 of 3 woven today"))

        let check = app.buttons["Mark as done"].firstMatch
        XCTAssertTrue(check.waitForExistence(timeout: 5))
        // NEDEN ekrana göre nokta? Buton etiketi her dokunuşta değişiyor; butona bağlı koordinat
        // her seferinde "Mark as done"u yeniden arardı. Hızlı dokunuşlar aynı noktaya düşsün.
        let frame = check.frame
        let point = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY))
        for _ in 0..<5 { point.tap() }
        // Tek sayıda dokunuş: Water yapıldı, satır 9 kareye çıktı.
        let woven = NSPredicate(format: "value BEGINSWITH '3 of 3 woven today'")
        expectation(for: woven, evaluatedWith: kilim)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(wovenSquares(kilim), start + 3)

        point.tap()
        let back = NSPredicate(format: "value BEGINSWITH '2 of 3 woven today'")
        expectation(for: back, evaluatedWith: kilim)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(wovenSquares(kilim), start)
    }

    @MainActor
    func testKilimCollectionShowsFinishedWeeks() throws {
        let app = launchApp(extraArguments: ["-ui-testing-sample-data", "3", "-ui-testing-today", "2026-12-31"])
        let kilim = kilimCard(in: app)
        XCTAssertTrue(kilim.waitForExistence(timeout: 5))
        kilim.tap()

        XCTAssertTrue(app.staticTexts["Your kilims"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "KilimCurrent").firstMatch.exists)
        let weeks = app.descendants(matching: .any).matching(identifier: "KilimWeek")
        XCTAssertTrue(weeks.firstMatch.waitForExistence(timeout: 5))
        // Örnek verinin geçmişi uzun; en fazla son 12 biten hafta doldurulur.
        // Tarih aralığının biçimi bölgeye göre değişiyor; desen adı ve günler yeterli.
        let label = weeks.firstMatch.label
        XCTAssertTrue(label.hasPrefix("Star, "), label)
        XCTAssertTrue(label.contains("21") && label.contains("27"), label)

        // Biten kilim hikâye görseli olarak paylaşılır.
        app.buttons["Share Star kilim"].firstMatch.tap()
        let shareSheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(shareSheet.waitForExistence(timeout: 10))
        attachScreenshot("Kilim share sheet")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Your kilims"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        XCTAssertTrue(kilim.waitForExistence(timeout: 5))
    }

    @MainActor
    func testKilimCollectionIsEmptyInTheFirstWeek() throws {
        let app = launchApp(extraArguments: ["-ui-testing-sample-data", "fresh"])
        let kilim = kilimCard(in: app)
        XCTAssertTrue(kilim.waitForExistence(timeout: 5))
        kilim.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "kilim-empty").firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "KilimWeek").firstMatch.exists)
    }

    @MainActor
    func testPaywallShowsAtFreeLimit() throws {
        // İlk sürümde Pro kapalı; paywall ancak Pro açıkken (eski davranış) görünür.
        let app = launchApp(extraArguments: ["-ui-testing-pro"])
        for name in ["Running", "Reading", "Water"] {
            addHabit(named: name, in: app)
        }

        app.buttons["Add Habit"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Your three spots are full"].waitForExistence(timeout: 3))
        // Ürünler StoreKit'ten: scheme'de .storekit yoksa yüklenemez, yeniden deneme görünür.
        let yearly = app.buttons[StoreKitIDs.yearly]
        let unavailable = app.descendants(matching: .any).matching(identifier: "paywall-unavailable").firstMatch
        let loaded = NSPredicate { _, _ in yearly.exists || unavailable.exists }
        wait(for: [XCTNSPredicateExpectation(predicate: loaded, object: nil)], timeout: 10)
        if yearly.exists {
            XCTAssertTrue(app.buttons[StoreKitIDs.lifetime].exists)
            XCTAssertTrue(app.buttons["Continue"].isEnabled)
        } else {
            XCTAssertFalse(app.buttons["Continue"].isEnabled)
            XCTAssertTrue(app.buttons["Try Again"].exists)
        }
        XCTAssertTrue(app.buttons["Restore Purchases"].exists)
        XCTAssertTrue(app.buttons["Manage Subscription"].exists)
        XCTAssertTrue(app.links["Terms of Use"].exists || app.buttons["Terms of Use"].exists)
        attachScreenshot("Paywall at free limit")

        app.buttons["Not now"].tap()
        let kilim = kilimCard(in: app)
        XCTAssertTrue(kilim.waitForExistence(timeout: 3))
        XCTAssertTrue(kilimValue(kilim).hasPrefix("0 of 3 woven today"))
        XCTAssertFalse(app.textFields["Name"].exists)
    }

    @MainActor
    private func cardNames(in app: XCUIApplication) -> [String] {
        let cards = app.descendants(matching: .any).matching(identifier: "HabitCard")
        return (0..<cards.count).compactMap { cards.element(boundBy: $0).staticTexts.firstMatch.label }
    }

    @MainActor
    private func archiveFromDetail(_ name: String, in app: XCUIApplication) {
        app.staticTexts[name].tap()
        let archive = app.buttons["Archive habit"]
        XCTAssertTrue(archive.waitForExistence(timeout: 5))
        archive.tap()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testArchiveRestoreAndDeleteFromArchive() throws {
        let app = launchApp(extraArguments: ["-ui-testing-pro"])
        for name in ["Running", "Reading", "Water"] {
            addHabit(named: name, in: app)
        }

        // Detaydan arşivle: listeden çıkar, limite sayılmaz.
        archiveFromDetail("Running", in: app)
        XCTAssertTrue(app.buttons["Archived (1)"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Running"].exists)
        addHabit(named: "Yoga", in: app)

        // Limitteyken geri almak paywall'u açar.
        app.buttons["Archived (1)"].tap()
        XCTAssertTrue(app.staticTexts["Running"].waitForExistence(timeout: 3))
        attachScreenshot("Archive")
        app.buttons["Restore"].tap()
        XCTAssertTrue(app.staticTexts["Your three spots are full"].waitForExistence(timeout: 3))
        app.buttons["Not now"].tap()

        // Kalıcı silme onay ister.
        app.buttons["Delete Running"].tap()
        let confirm = app.buttons["Delete"].firstMatch
        XCTAssertTrue(app.staticTexts["This removes the habit and its entire history. Past kilims stay."].waitForExistence(timeout: 3))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Archived habits appear here."].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        XCTAssertFalse(app.buttons["Archived (1)"].waitForExistence(timeout: 2))
        XCTAssertEqual(cardNames(in: app), ["Reading", "Water", "Yoga"])
    }

    @MainActor
    func testArchivedHabitCanBeRestoredUnderTheLimit() throws {
        let app = launchApp()
        addHabit(named: "Running", in: app)
        addHabit(named: "Reading", in: app)
        archiveFromDetail("Running", in: app)
        XCTAssertTrue(app.buttons["Archived (1)"].waitForExistence(timeout: 3))
        app.buttons["Archived (1)"].tap()
        app.buttons["Restore"].tap()
        XCTAssertTrue(app.staticTexts["Archived habits appear here."].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        // Geri alınan listenin sonuna geçer.
        XCTAssertTrue(app.staticTexts["Running"].waitForExistence(timeout: 3))
        XCTAssertEqual(cardNames(in: app), ["Reading", "Running"])
    }

    @MainActor
    func testDraggingReordersHabitsAndOrderSurvivesReload() throws {
        let app = launchApp()
        for name in ["Running", "Reading", "Water"] {
            addHabit(named: name, in: app)
        }
        let water = app.staticTexts["Water"]
        let running = app.staticTexts["Running"]
        XCTAssertEqual(cardNames(in: app), ["Running", "Reading", "Water"])
        water.press(forDuration: 1.0, thenDragTo: running, withVelocity: .slow, thenHoldForDuration: 1.0)

        let reordered = NSPredicate { _, _ in self.cardNames(in: app) == ["Water", "Running", "Reading"] }
        wait(for: [XCTNSPredicateExpectation(predicate: reordered, object: nil)], timeout: 5)
        // Detaya gidip dönmek listeyi repository'den yeniden okur.
        app.staticTexts["Reading"].tap()
        XCTAssertTrue(app.staticTexts["Longest streak"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(water.waitForExistence(timeout: 3))
        XCTAssertEqual(cardNames(in: app), ["Water", "Running", "Reading"])
    }

    @MainActor
    func testSettingsShowsArchiveBackupNotificationsPrivacyAndVersion() throws {
        let app = launchApp(extraArguments: ["-ui-testing-sample-data", "3"])
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Export Backup"].exists)
        XCTAssertTrue(app.buttons["Import Backup"].exists)
        // Testlerde iCloud yok: otomatik yedek kapalı görünür, uygulama çalışır.
        let iCloud = app.descendants(matching: .any).matching(identifier: "icloud-backup-status").firstMatch
        XCTAssertTrue(iCloud.exists)
        XCTAssertTrue("\(iCloud.label) \(iCloud.value ?? "")".contains("Off"), iCloud.debugDescription)
        XCTAssertTrue(app.staticTexts["Reminders"].exists || app.otherElements["Reminders"].exists)
        attachScreenshot("Settings")
        // Büyük başlıkta sürüm satırı ilk ekranın altında kalıyor.
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Version"].exists || app.otherElements["Version"].exists)
        app.swipeDown()

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Archive'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Archived habits appear here."].waitForExistence(timeout: 3))
        attachScreenshot("Archive")
    }

    @MainActor
    func testOnboardingPicksPresetsAndAddsThem() throws {
        let app = launchApp(extraArguments: ["-ui-testing-onboarding"])
        XCTAssertTrue(app.staticTexts["Weave your week"].waitForExistence(timeout: 5))
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["One row a day"].waitForExistence(timeout: 3))
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["Pick a few to start"].waitForExistence(timeout: 3))
        app.buttons["Read"].tap()
        app.buttons["Walk"].tap()
        attachScreenshot("Onboarding presets")
        app.buttons["Add 2 Habits"].tap()
        XCTAssertTrue(app.staticTexts["Read"].waitForExistence(timeout: 5))
        XCTAssertEqual(cardNames(in: app), ["Read", "Walk"])
    }

    @MainActor
    func testOnboardingCanBeSkipped() throws {
        let app = launchApp(extraArguments: ["-ui-testing-onboarding"])
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 5))
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.staticTexts["No habits yet"].waitForExistence(timeout: 5))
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

        let longest = app.staticTexts["Longest streak"]
        XCTAssertTrue(longest.waitForExistence(timeout: 5))
        XCTAssertEqual(longest.value as? String, "0")

        // Takvimde geçmiş bir güne dokunmak o günü işaretlemeli. Dün geçen aydaysa
        // (ayın 1'i) önce bir önceki aya geçilir.
        if !app.buttons[yesterday].exists {
            app.buttons["Previous month"].tap()
        }
        app.buttons[yesterday].firstMatch.tap()
        XCTAssertEqual(longest.value as? String, "1")
        attachScreenshot("Detail after marking yesterday")

        app.buttons["Delete habit"].tap()
        let confirm = app.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 2))
        confirm.tap()

        XCTAssertTrue(app.staticTexts["No habits yet"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testDetailGoesBackWithEdgeSwipeAndBackButton() throws {
        let app = launchApp()
        addHabit(named: "Running", in: app)
        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").firstMatch
        let delete = app.buttons["Delete habit"]

        // Kenardan kaydırma: sistemin geri hareketi özel tasarımda da çalışmalı.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).tap()
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        XCTAssertFalse(delete.exists)

        // Sistemin geri butonu.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).tap()
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        XCTAssertFalse(delete.exists)
    }

    @MainActor
    func testFreeLaunchAddsFourthHabitWithoutPaywall() throws {
        let app = launchApp()
        for name in ["Running", "Reading", "Water", "Yoga"] {
            addHabit(named: name, in: app)
        }
        XCTAssertFalse(app.staticTexts["Your three spots are full"].exists)
        XCTAssertEqual(cardNames(in: app), ["Running", "Reading", "Water", "Yoga"])
    }

    @MainActor
    func testSuggestionsShowRemainingQuota() throws {
        let app = launchApp(extraArguments: ["-ui-testing-suggestions", "quota"])
        app.buttons["Get AI Suggestions"].tap()
        app.buttons["Suggest"].tap()
        XCTAssertTrue(app.staticTexts["3 AI suggestions left today"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSuggestionsDailyLimitOffersManualAdd() throws {
        let app = launchApp(extraArguments: ["-ui-testing-suggestions", "limit"])
        app.buttons["Get AI Suggestions"].tap()
        app.buttons["Suggest"].tap()
        XCTAssertTrue(app.staticTexts["You've used today's AI suggestions. Try again tomorrow."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Couldn't get suggestions"].exists)
        attachScreenshot("AI daily limit")

        app.buttons["Add a habit yourself"].tap()
        let nameField = app.textFields["Name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Stretch")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Stretch"].waitForExistence(timeout: 5))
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

        app.buttons["Suggest"].tap()
        XCTAssertTrue(app.staticTexts["Light movement after meals helps digestion and sleep."]
            .waitForExistence(timeout: 5))
        attachScreenshot("Suggestions with reasons")

        app.buttons["Add Evening walk"].tap()
        XCTAssertTrue(app.buttons["Added Evening walk"].waitForExistence(timeout: 3))

        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts["Evening walk"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testRemindMeWithNotificationsOffShowsAlertAndStaysOff() throws {
        let app = launchApp(extraArguments: ["-ui-testing-notifications", "denied"])
        app.buttons["Add Habit"].firstMatch.tap()
        let remindMe = app.switches["Remind me"]
        XCTAssertTrue(remindMe.waitForExistence(timeout: 5))
        XCTAssertEqual(remindMe.value as? String, "0")

        remindMe.switches.firstMatch.tap()

        let alert = app.alerts["Notifications are off"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.buttons["Open Settings"].exists)
        attachScreenshot("Notifications are off alert")
        alert.buttons["Not now"].tap()

        XCTAssertFalse(alert.exists)
        XCTAssertEqual(remindMe.value as? String, "0")
        XCTAssertFalse(app.datePickers.firstMatch.exists)
    }

    @MainActor
    func testRemindMeShowsTimeAndDays() throws {
        let app = launchApp()
        app.buttons["Add Habit"].firstMatch.tap()
        let remindMe = app.switches["Remind me"]
        XCTAssertTrue(remindMe.waitForExistence(timeout: 5))

        remindMe.switches.firstMatch.tap()

        XCTAssertTrue(app.staticTexts["Every day"].waitForExistence(timeout: 3))
        XCTAssertEqual(remindMe.value as? String, "1")
        app.buttons["Saturday"].tap()
        app.buttons["Sunday"].tap()
        XCTAssertTrue(app.staticTexts["Weekdays"].waitForExistence(timeout: 2))
        attachScreenshot("Reminder card")
    }

    @MainActor
    func testDetailShowsNotificationsOffAndOpensSettings() throws {
        // Örnek verideki "Reading" alışkanlığının hatırlatıcısı var; izin kapalı.
        let app = launchApp(extraArguments: ["-ui-testing-sample-data", "3", "-ui-testing-notifications", "denied"])
        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").element(boundBy: 1)
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()

        let off = app.buttons["reminder-off"]
        XCTAssertTrue(off.waitForExistence(timeout: 5))
        XCTAssertEqual(off.label, "Reminder, notifications off")
        attachScreenshot("Detail notifications off")

        off.tap()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10))
        settings.terminate()
    }

    @MainActor
    func testAddingWeeklyGoalShowsWeekProgress() throws {
        let app = launchApp()
        app.buttons["Add Habit"].firstMatch.tap()
        let nameField = app.textFields["Name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Swim")

        app.buttons["Weekly"].tap()
        XCTAssertTrue(app.staticTexts["3 times a week"].waitForExistence(timeout: 3))
        app.buttons["More days"].tap()
        XCTAssertTrue(app.staticTexts["4 times a week"].waitForExistence(timeout: 3))
        // Yeni alışkanlıkta not yok: değişecek bir seri yok.
        XCTAssertFalse(app.descendants(matching: .any)["goal-change-note"].exists)
        attachScreenshot("Weekly goal in form")
        app.buttons["Save"].tap()

        XCTAssertTrue(app.staticTexts["0/4 this week"].waitForExistence(timeout: 5))
        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").firstMatch
        card.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1/4 this week"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPauseAndResumeFromDetail() throws {
        let app = launchApp()
        addHabit(named: "Running", in: app)
        let card = app.descendants(matching: .any).matching(identifier: "HabitCard").firstMatch
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).tap()

        let pause = app.buttons["Pause habit"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        for _ in 0..<4 where !pause.isHittable { app.swipeUp() }
        pause.tap()

        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        XCTAssertFalse(pause.exists)
        for _ in 0..<4 where !resume.isHittable { app.swipeDown() }
        attachScreenshot("Paused detail")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Paused"].waitForExistence(timeout: 5))

        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).tap()
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["No streak yet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Paused"].exists)
    }
}
