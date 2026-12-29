//
//  WidgetRulesTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@Suite("Deep Links")
struct DeepLinkTests {
    @Test("Links round-trip through their URLs")
    func roundTrip() {
        let id = UUID()
        for link in [DeepLink.home, .newHabit, .habit(id)] {
            #expect(DeepLink(url: link.url) == link)
        }
    }

    @Test("Habit link carries the habit id")
    func habitURL() {
        let id = UUID()
        #expect(DeepLink.habit(id).url.absoluteString == "habitkit://habit/\(id.uuidString)")
    }

    @Test("Unknown or malformed URLs are ignored")
    func rejectsUnknown() {
        #expect(DeepLink(url: URL(string: "https://home")!) == nil)
        #expect(DeepLink(url: URL(string: "habitkit://settings")!) == nil)
        #expect(DeepLink(url: URL(string: "habitkit://habit/not-a-uuid")!) == nil)
        #expect(DeepLink(url: URL(string: "habitkit://habit")!) == nil)
    }
}

@Suite("Widget Rules")
struct WidgetRulesTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    private func habit(_ name: String) -> Habit {
        Habit(name: name, icon: "star", color: .blue)
    }

    @Test("Timeline has now and the next midnight")
    func entryDates() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 21, minute: 40))!
        let dates = WidgetRules.entryDates(now: now, calendar: calendar)
        #expect(dates == [now, calendar.date(from: DateComponents(year: 2026, month: 12, day: 29))!])
    }

    @Test("Selected habit is shown, deleted selection falls back to the first habit")
    func selection() {
        let habits = [habit("Running"), habit("Reading")]
        #expect(WidgetRules.habit(in: habits, selectedID: habits[1].id)?.id == habits[1].id)
        #expect(WidgetRules.habit(in: habits, selectedID: UUID())?.id == habits[0].id)
        #expect(WidgetRules.habit(in: habits, selectedID: nil)?.id == habits[0].id)
        #expect(WidgetRules.habit(in: [], selectedID: nil) == nil)
    }

    @Test("Overflow counts habits that do not fit")
    func overflow() {
        let habits = (1...5).map { habit("Habit \($0)") }
        let three = WidgetRules.visible(habits, limit: 3)
        #expect(three.shown.map(\.id) == habits.prefix(3).map(\.id))
        #expect(three.overflow == 2)
        #expect(WidgetRules.visible(habits, limit: 6).overflow == 0)
    }

    @Test("Last seven days end today")
    func lastDays() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 9))!
        let days = WidgetRules.lastDays(7, today: now, calendar: calendar)
        #expect(days.count == 7)
        #expect(days.last == calendar.startOfDay(for: now))
        #expect(days.first == calendar.date(from: DateComponents(year: 2026, month: 12, day: 22)))
    }

    @Test("Grid fills the width with as many weeks as fit the height")
    func weeksToFill() {
        // Hücre = 86.8 / 8.68 = 10, boşluk 2.8: 26 hafta = 26*10 + 25*2.8 = 330.
        #expect(StaticHabitGrid.weeksToFill(width: 330, height: 86.8) == 26)
        #expect(StaticHabitGrid.weeksToFill(width: 329, height: 86.8) == 25)
        // Alan daralınca hafta azalır, hiçbir zaman 1'in altına inmez.
        #expect(StaticHabitGrid.weeksToFill(width: 5, height: 86.8) == 1)
        #expect(StaticHabitGrid.weeksToFill(width: 0, height: 0) == 1)
    }
}
