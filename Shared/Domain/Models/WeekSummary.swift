//
//  WeekSummary.swift
//  HabitKit
//

import Foundation

/// Ana ekrandaki ve büyük widget'taki 7 günlük özet.
nonisolated struct WeekSummary: Equatable, Sendable {
    nonisolated struct Day: Equatable, Identifiable, Sendable {
        let date: Date
        /// O gün yapılan alışkanlıkların renkleri, alışkanlık listesindeki sırayla.
        let completedColors: [HabitColor]
        /// O gün beklenen alışkanlık sayısı (yapılanlar dahil); sütunun dilim sayısı.
        let expectedCount: Int
        var id: Date { date }
    }

    /// En eskiden bugüne 7 gün; son eleman bugün.
    let days: [Day]
    /// Bütün alışkanlıklar; duraklatılanlar dahil.
    let habitCount: Int

    var today: Day? { days.last }

    // NEDEN her günün kendi toplamı? Takibi başlamamış, duraklatılmış ya da haftalık hedefine hâlâ
    // yetişebilecek alışkanlık o gün eksik değil; toplamda sayılsaydı gün haksız yere eksik görünürdü.
    // Kural StreakCalculator.isExpected'da.
    static func make(habits: [Habit], today: Date = .now, calendar: Calendar = .current) -> WeekSummary {
        let todayStart = calendar.startOfDay(for: today)
        let streaks = habits.map { $0.streaks(today: today, calendar: calendar) }
        let days = (0..<7).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: todayStart)!
            let day = CalendarDay(date, timeZone: calendar.timeZone)
            let colors = habits.filter { $0.completedDays.contains(day) }.map(\.color)
            let expected = streaks.filter { $0.isExpected(on: day) }.count
            return Day(date: date, completedColors: colors, expectedCount: expected)
        }
        return WeekSummary(days: days, habitCount: habits.count)
    }
}
