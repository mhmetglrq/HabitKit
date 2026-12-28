//
//  WeekSummaryTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@Suite("Week Summary")
struct WeekSummaryTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 18))! }

    func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: today))!
    }

    func habit(_ color: HabitColor, doneOn offsets: [Int]) -> Habit {
        Habit(name: "\(color)", icon: "star", color: color, createdAt: day(-30), completions: Set(offsets.map(day)))
    }

    @Test("Covers the last seven days ending today")
    func sevenDays() {
        let summary = WeekSummary.make(habits: [], today: today, calendar: calendar)

        #expect(summary.days.map(\.date) == (-6...0).map(day))
        #expect(summary.today?.date == day(0))
        #expect(summary.habitCount == 0)
        #expect(summary.days.allSatisfy { $0.completedColors.isEmpty })
    }

    @Test("Completed colors keep the habit order")
    func order() {
        let habits = [habit(.green, doneOn: [0, -1]), habit(.orange, doneOn: [-1]), habit(.blue, doneOn: [0, -1])]

        let summary = WeekSummary.make(habits: habits, today: today, calendar: calendar)

        #expect(summary.days[6].completedColors == [.green, .blue])
        #expect(summary.days[5].completedColors == [.green, .orange, .blue])
        #expect(summary.days[4].completedColors == [])
        #expect(summary.habitCount == 3)
    }

    @Test("Works with more than three habits")
    func manyHabits() {
        let colors: [HabitColor] = [.red, .orange, .yellow, .green, .mint, .blue]
        let habits = colors.enumerated().map { index, color in habit(color, doneOn: index.isMultiple(of: 2) ? [0] : []) }

        let summary = WeekSummary.make(habits: habits, today: today, calendar: calendar)

        #expect(summary.habitCount == 6)
        #expect(summary.today?.completedColors == [.red, .yellow, .mint])
    }

    @Test("Future completions are not shown")
    func noFuture() {
        let summary = WeekSummary.make(habits: [habit(.green, doneOn: [1, 2])], today: today, calendar: calendar)

        #expect(summary.days.allSatisfy { $0.date <= day(0) })
        #expect(summary.days.allSatisfy { $0.completedColors.isEmpty })
    }
}
