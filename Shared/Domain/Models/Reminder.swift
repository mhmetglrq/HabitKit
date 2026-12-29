//
//  Reminder.swift
//  HabitKit
//

import Foundation

/// Alışkanlığın günlük hatırlatıcısı: saat ve hangi hafta günleri.
nonisolated struct Reminder: Hashable, Sendable {
    var hour: Int
    var minute: Int
    /// 1 = pazar ... 7 = cumartesi (Calendar ile aynı numaralama). Boş olamaz.
    var weekdays: Set<Int>

    static let everyDay: Set<Int> = Set(1...7)
    static let `default` = Reminder(hour: 9, minute: 0, weekdays: everyDay)

    init(hour: Int, minute: Int, weekdays: Set<Int>) {
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
    }

    var minutesOfDay: Int { hour * 60 + minute }

    /// Saklanan biçim: bit 0 = pazar.
    var weekdayMask: Int {
        weekdays.reduce(0) { $0 | (1 << ($1 - 1)) }
    }

    /// Saklanan değerlerden; kapalıysa (dakika < 0 ya da gün yok) nil.
    init?(minutesOfDay: Int, weekdayMask: Int) {
        let weekdays = Set((1...7).filter { weekdayMask & (1 << ($0 - 1)) != 0 })
        guard (0..<24 * 60).contains(minutesOfDay), !weekdays.isEmpty else { return nil }
        self.init(hour: minutesOfDay / 60, minute: minutesOfDay % 60, weekdays: weekdays)
    }

    /// "Every day", "Weekdays", "Weekends" ya da kısa gün adları (hafta başı bölge ayarından).
    func daysSummary(calendar: Calendar = .current) -> String {
        switch weekdays {
        case Self.everyDay: return "Every day"
        case Set(2...6): return "Weekdays"
        case [1, 7]: return "Weekends"
        default:
            let symbols = calendar.shortStandaloneWeekdaySymbols
            return Self.ordered(weekdays, calendar: calendar).map { symbols[$0 - 1] }.joined(separator: ", ")
        }
    }

    /// Hafta günleri, kullanıcının hafta başından başlayarak.
    static func ordered(_ weekdays: Set<Int> = everyDay, calendar: Calendar = .current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }.filter(weekdays.contains)
    }
}
