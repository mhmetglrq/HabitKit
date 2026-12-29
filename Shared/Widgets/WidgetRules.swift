//
//  WidgetRules.swift
//  HabitKit
//

import Foundation

/// Widget'ların görünümden bağımsız kuralları; testlerle sabitleniyor.
nonisolated enum WidgetRules {
    /// Timeline girişleri: şimdi ve bir sonraki gece yarısı. NEDEN gece yarısı? Gün değişince
    /// "bugün" işaretleri ve seriler uygulama açılmadan da sıfırlansın.
    static func entryDates(now: Date, calendar: Calendar = .current) -> [Date] {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        return [now, tomorrow]
    }

    /// Seçili alışkanlık; seçim yoksa ya da silinmişse ilk alışkanlık.
    static func habit(in habits: [Habit], selectedID: UUID?) -> Habit? {
        selectedID.flatMap { id in habits.first { $0.id == id } } ?? habits.first
    }

    /// Duraklatılanlar listenin sonuna; kendi aralarında sıra korunur.
    // NEDEN? Widget'ta sığan satırlar bugün yapılacaklara ayrılsın; "+N" de bu sırayla sayılır.
    static func todayOrder(_ habits: [Habit], today: Date, calendar: Calendar = .current) -> [Habit] {
        let active = habits.filter { !$0.isPaused(on: today, calendar: calendar) }
        let paused = habits.filter { $0.isPaused(on: today, calendar: calendar) }
        return active + paused
    }

    /// Sığan kadar alışkanlık ve sığmayanların sayısı ("+N").
    static func visible(_ habits: [Habit], limit: Int) -> (shown: [Habit], overflow: Int) {
        (Array(habits.prefix(limit)), max(0, habits.count - limit))
    }

    /// Bugün dahil son `count` gün, en eskiden bugüne.
    static func lastDays(_ count: Int, today: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: today)
        return (0..<count).reversed().map { calendar.date(byAdding: .day, value: -$0, to: start)! }
    }
}
