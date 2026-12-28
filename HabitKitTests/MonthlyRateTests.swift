//
//  MonthlyRateTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@Suite("Monthly Completion Rate")
struct MonthlyRateTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 20))! }

    @Test("Current month counts only days up to today")
    func currentMonth() {
        // 1-10 Aralık: 10 gün, 5'i yapıldı.
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: date(1, 1),
                          completions: Set([1, 3, 5, 7, 9].map { date(12, $0) }))

        #expect(habit.completionRate(inMonthOf: today, today: today, calendar: calendar) == 0.5)
    }

    @Test("Past month counts every day of that month")
    func pastMonth() {
        // Kasım 30 gün, 15'i yapıldı.
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: date(1, 1),
                          completions: Set((1...15).map { date(11, $0) }))

        #expect(habit.completionRate(inMonthOf: date(11, 20), today: today, calendar: calendar) == 0.5)
    }

    @Test("Month starts counting from the tracking start")
    func startsAtTrackingStart() {
        // 6 Aralık'ta oluşturuldu: 6-10 arası 5 gün, 4'ü yapıldı.
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: date(12, 6),
                          completions: Set([6, 7, 8, 10].map { date(12, $0) }))

        #expect(habit.completionRate(inMonthOf: today, today: today, calendar: calendar) == 0.8)
    }

    @Test("Days marked before creation extend the tracking start")
    func markedBeforeCreation() {
        // Bugün oluşturuldu ama 1 Aralık işaretli: başlangıç 1 Aralık, 10 gün, 2 yapıldı.
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: today,
                          completions: [date(12, 1), date(12, 10)])

        #expect(habit.completionRate(inMonthOf: today, today: today, calendar: calendar) == 0.2)
    }

    @Test("Months before tracking and future months are zero")
    func outsideTracking() {
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: date(12, 1),
                          completions: [date(12, 1)])

        #expect(habit.completionRate(inMonthOf: date(11, 15), today: today, calendar: calendar) == 0)
        #expect(habit.completionRate(inMonthOf: date(1, 15, year: 2027), today: today, calendar: calendar) == 0)
    }
}
