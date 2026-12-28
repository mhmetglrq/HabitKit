//
//  Habit.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation

nonisolated struct Habit: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var details: String
    var icon: String
    var color: HabitColor
    let createdAt: Date
    /// Tamamlanan günler; saat diliminden bağımsız.
    var completedDays: Set<CalendarDay>
    var reminder: Reminder?

    init(id: UUID = UUID(), name: String, details: String = "", icon: String, color: HabitColor, createdAt: Date = .now, completedDays: Set<CalendarDay> = [], reminder: Reminder? = nil) {
        self.id = id
        self.name = name
        self.details = details
        self.icon = icon
        self.color = color
        self.createdAt = createdAt
        self.completedDays = completedDays
        self.reminder = reminder
    }

    /// Yerel tarihlerle kolaylık: her tarih cihazın saat dilimindeki gününe çevrilir.
    init(id: UUID = UUID(), name: String, details: String = "", icon: String, color: HabitColor, createdAt: Date = .now, completions: Set<Date>, timeZone: TimeZone = .current, reminder: Reminder? = nil) {
        self.init(id: id, name: name, details: details, icon: icon, color: color, createdAt: createdAt,
                  completedDays: Set(completions.map { CalendarDay($0, timeZone: timeZone) }), reminder: reminder)
    }

    // `calendar` parametreleri sadece saat dilimi için okunuyor; gün hesabı hep miladi (CalendarDay).
    func isCompleted(on date: Date, calendar: Calendar = .current) -> Bool {
        completedDays.contains(CalendarDay(date, timeZone: calendar.timeZone))
    }

    func currentStreak(today: Date = .now, calendar: Calendar = .current) -> Int {
        var day = CalendarDay(today, timeZone: calendar.timeZone)

        if !completedDays.contains(day) {
            day = day.adding(days: -1)
        }

        var streak = 0
        while completedDays.contains(day) {
            streak += 1
            day = day.adding(days: -1)
        }
        return streak
    }

    func longestStreak(calendar: Calendar = .current) -> Int {
        var longest = 0
        var current = 0
        var previous: CalendarDay?

        for day in completedDays.sorted() {
            if let previous, previous.adding(days: 1) == day {
                current += 1
            } else {
                current = 1
            }
            longest = max(longest, current)
            previous = day
        }
        return longest
    }

    /// Takibin başladığı gün: createdAt ile bugüne kadarki ilk tamamlamanın erken olanı.
    // NEDEN en erken gün? Kullanıcı oluşturmadan önceki günleri de işaretleyebiliyor;
    // başlangıcı sadece createdAt alsaydık oran 1'i geçebilirdi.
    func trackingStartDay(today: Date = .now, calendar: Calendar = .current) -> CalendarDay {
        let timeZone = calendar.timeZone
        let todayDay = CalendarDay(today, timeZone: timeZone)
        let earliestPast = completedDays.filter { $0 <= todayDay }.min()
        return min(CalendarDay(createdAt, timeZone: timeZone), earliestPast ?? todayDay, todayDay)
    }

    func trackingStart(today: Date = .now, calendar: Calendar = .current) -> Date {
        trackingStartDay(today: today, calendar: calendar).date(timeZone: calendar.timeZone)
    }

    /// Tamamlanan gün / takip edilen gün. 0...1 arası.
    func completionRate(today: Date = .now, calendar: Calendar = .current) -> Double {
        rate(from: trackingStartDay(today: today, calendar: calendar),
             through: CalendarDay(today, timeZone: calendar.timeZone))
    }

    /// Verilen tarihin ayında, takip başladıktan bugüne kadar geçen günlerdeki oran.
    /// Takip başlamadan önceki ya da gelecekteki bir ay için 0.
    func completionRate(inMonthOf month: Date, today: Date = .now, calendar: Calendar = .current) -> Double {
        let monthDay = CalendarDay(month, timeZone: calendar.timeZone)
        let firstOfMonth = CalendarDay(year: monthDay.year, month: monthDay.month, day: 1)
        let firstOfNext = monthDay.month == 12
            ? CalendarDay(year: monthDay.year + 1, month: 1, day: 1)
            : CalendarDay(year: monthDay.year, month: monthDay.month + 1, day: 1)
        let start = max(firstOfMonth, trackingStartDay(today: today, calendar: calendar))
        let end = min(firstOfNext.adding(days: -1), CalendarDay(today, timeZone: calendar.timeZone))
        guard start <= end else { return 0 }
        return rate(from: start, through: end)
    }

    private func rate(from first: CalendarDay, through last: CalendarDay) -> Double {
        let done = completedDays.filter { $0 >= first && $0 <= last }
        let trackedDays = first.days(to: last) + 1
        return min(1, Double(done.count) / Double(max(trackedDays, 1)))
    }

    mutating func toggleCompletion(on date: Date, calendar: Calendar = .current) {
        let day = CalendarDay(date, timeZone: calendar.timeZone)
        if completedDays.contains(day) {
            completedDays.remove(day)
        } else {
            completedDays.insert(day)
        }
    }
}
