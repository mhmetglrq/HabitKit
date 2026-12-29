//
//  CalendarDayTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@Suite("Calendar Day")
struct CalendarDayTests {
    let istanbul = TimeZone(identifier: "Europe/Istanbul")!
    let newYork = TimeZone(identifier: "America/New_York")!
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func calendar(_ timeZone: TimeZone, identifier: Calendar.Identifier = .gregorian, firstWeekday: Int = 2) -> Calendar {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = timeZone
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    /// Eski biçim: verilen saat dilimindeki gece yarısı.
    private func legacyMidnight(_ year: Int, _ month: Int, _ day: Int, in timeZone: TimeZone) -> Date {
        calendar(timeZone).date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test("Day number matches calendar arithmetic, weekday included")
    func dayNumber() {
        let epoch = CalendarDay(year: 1970, month: 1, day: 1)
        #expect(epoch.dayNumber == 0)
        var current = CalendarDay(year: 1999, month: 12, day: 25)
        // Artık yıllar (2000, 2024, 2028) ve 2100 (artık değil) dahil.
        for _ in 0..<40 {
            #expect(current.dayNumber == epoch.days(to: current))
            #expect(((current.dayNumber % 7 + 7 + 4) % 7) + 1 == current.weekday)
            current = current.adding(days: 1_000 + 7)
        }
    }

    @Test("Day round-trips through its text form and rejects invalid text")
    func textForm() {
        let day = CalendarDay(year: 2026, month: 3, day: 8)
        #expect(day.string == "2026-03-08")
        #expect(CalendarDay(string: "2026-03-08") == day)
        #expect(CalendarDay(string: "2026-02-31") == nil)
        #expect(CalendarDay(string: "2026-13-01") == nil)
        #expect(CalendarDay(string: "yesterday") == nil)
    }

    @Test("A day marked in Istanbul is the same day in New York and Tokyo")
    func sameDayAcrossTimeZones() {
        let marked = legacyMidnight(2026, 12, 10, in: istanbul)
        let expected = CalendarDay(year: 2026, month: 12, day: 10)
        #expect(CalendarDay.fromLegacyMidnight(marked, timeZone: istanbul) == expected)
        #expect(CalendarDay.fromLegacyMidnight(marked, timeZone: newYork) == expected)
        #expect(CalendarDay.fromLegacyMidnight(marked, timeZone: tokyo) == expected)
    }

    @Test("Streak does not change when the device moves between time zones")
    func streakAcrossTimeZones() {
        // İstanbul'da işaretlenmiş 10–12 Aralık; sonra kullanıcı New York'a ve Tokyo'ya gidiyor.
        let days = Set((10...12).map { CalendarDay.fromLegacyMidnight(legacyMidnight(2026, 12, $0, in: istanbul), timeZone: istanbul) })
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: legacyMidnight(2026, 12, 1, in: istanbul), completedDays: days)
        // İstanbul'da 12 Aralık öğlen: New York'ta sabah 04:00, Tokyo'da 18:00; üçünde de 12 Aralık.
        let now = calendar(istanbul).date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12))!
        for zone in [istanbul, newYork, tokyo] {
            let local = calendar(zone)
            #expect(habit.currentStreak(today: now, calendar: local) == 3, "\(zone.identifier)")
            #expect(habit.isCompleted(on: now, calendar: local), "\(zone.identifier)")
            #expect(habit.longestStreak(calendar: local) == 3)
        }
    }

    @Test("Daylight saving changes do not break a streak", arguments: [
        (2026, 3, 8),   // ABD'de ileri alma: 23 saatlik gün
        (2026, 11, 1),  // ABD'de geri alma: 25 saatlik gün
    ])
    func daylightSaving(year: Int, month: Int, day: Int) {
        let local = calendar(newYork)
        let transition = local.date(from: DateComponents(year: year, month: month, day: day))!
        // Geçiş gününün iki gün öncesinden iki gün sonrasına, cihazda yerel tarihlerle işaretleniyor.
        let dates = (-2...2).map { local.date(byAdding: .day, value: $0, to: transition)! }
        let habit = Habit(name: "Run", icon: "figure.run", color: .green, createdAt: dates[0], completions: Set(dates), timeZone: newYork)
        let lastEvening = local.date(byAdding: .hour, value: 21, to: dates[4])!

        #expect(habit.completedDays.count == 5)
        #expect(habit.currentStreak(today: lastEvening, calendar: local) == 5)
        #expect(habit.longestStreak(calendar: local) == 5)
        let first = CalendarDay(dates[0], timeZone: newYork)
        #expect(first.adding(days: 4) == CalendarDay(dates[4], timeZone: newYork))
        #expect(first.days(to: CalendarDay(dates[4], timeZone: newYork)) == 4)
    }

    @Test("Days are Gregorian on Buddhist and Islamic calendar devices", arguments: [
        Calendar.Identifier.buddhist, .islamicUmmAlQura,
    ])
    func nonGregorianDevice(identifier: Calendar.Identifier) {
        let device = calendar(istanbul, identifier: identifier, firstWeekday: 7)
        let now = calendar(istanbul).date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 9))!
        let today = CalendarDay(now, timeZone: device.timeZone)

        // Saklanan gün cihazın takviminden bağımsız: 2569 (Budist) ya da 1448 (Hicri) değil.
        #expect(today == CalendarDay(year: 2026, month: 12, day: 28))
        #expect(today.string == "2026-12-28")

        var habit = Habit(name: "Read", icon: "book", color: .orange, createdAt: now.addingTimeInterval(-5 * 86_400))
        for offset in 0..<3 { habit.toggleCompletion(on: now.addingTimeInterval(Double(-offset) * 86_400), calendar: device) }
        #expect(habit.completedDays == [today, today.adding(days: -1), today.adding(days: -2)])
        #expect(habit.currentStreak(today: now, calendar: device) == 3)

        // Hafta başı yine kullanıcının bölge ayarından: grid'in her sütunu o günle başlar.
        let columns = StaticHabitGrid.columns(weeks: 2, today: now, calendar: device)
        let firstDay = columns[0][0]!
        #expect(device.component(.weekday, from: firstDay) == device.firstWeekday)
    }
}
