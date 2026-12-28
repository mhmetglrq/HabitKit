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
        var id: Date { date }
    }

    /// En eskiden bugüne 7 gün; son eleman bugün.
    let days: [Day]
    let habitCount: Int

    var today: Day? { days.last }

    // NEDEN her gün için aynı N? Sütun "o günkü listenin" değil, bugünkü listenin dilimlerine
    // bölünüyor. Böylece sütunlar yan yana kıyaslanabilir ve 3'ten fazla alışkanlıkta da
    // sadece dilimler incelir.
    static func make(habits: [Habit], today: Date = .now, calendar: Calendar = .current) -> WeekSummary {
        let todayStart = calendar.startOfDay(for: today)
        let days = (0..<7).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: todayStart)!
            let colors = habits.filter { $0.isCompleted(on: date, calendar: calendar) }.map(\.color)
            return Day(date: date, completedColors: colors)
        }
        return WeekSummary(days: days, habitCount: habits.count)
    }
}
