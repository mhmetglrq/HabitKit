//
//  DesignSystemTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@Suite("Design System")
struct DesignSystemTests {

    @Test("Filled symbol resolves to its outline when one exists")
    func outlineExists() {
        #expect(HabitIcon.outlineName(for: "book.fill", symbolExists: { $0 == "book" }) == "book")
    }

    @Test("Filled symbol stays filled when no outline exists")
    func outlineMissing() {
        #expect(HabitIcon.outlineName(for: "drop.fill", symbolExists: { _ in false }) == "drop.fill")
    }

    @Test("Outline symbol is used as is")
    func alreadyOutline() {
        #expect(HabitIcon.outlineName(for: "figure.walk", symbolExists: { _ in true }) == "figure.walk")
    }

    @Test("Real SF Symbols resolve to outline variants")
    func realSymbols() {
        #expect(HabitIcon.outlineName(for: "book.fill") == "book")
        #expect(HabitIcon.outlineName(for: "moon.fill") == "moon")
    }

    @Test("Static grid ends with this week and hides future days")
    func gridColumns() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday
        calendar.timeZone = TimeZone(identifier: "UTC")!
        // 2026-12-30 is a Wednesday.
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 15)))

        let columns = StaticHabitGrid.columns(weeks: 3, today: today, calendar: calendar)

        #expect(columns.count == 3)
        let thisWeek = try #require(columns.last)
        let monday = try #require(thisWeek[0])
        #expect(calendar.component(.weekday, from: monday) == 2)
        #expect(thisWeek[2] == calendar.startOfDay(for: today))
        #expect(thisWeek[3] == nil)
        #expect(thisWeek[6] == nil)
        #expect(columns[0].allSatisfy { $0 != nil })
        #expect(columns[0][0] == calendar.date(byAdding: .day, value: -14, to: monday))
    }
}
