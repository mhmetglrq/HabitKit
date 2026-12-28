//
//  StreakLabels.swift
//  HabitKit
//

import Foundation

/// Kart, detay ve widget'larda seri metinleri. Hepsi aynı yerden çıksın ki birbirini tutsun.
nonisolated enum StreakLabels {
    /// Kartın alt satırı: "4-day streak", "4-week streak · 2/3 this week", "Paused".
    static func cardLine(for habit: Habit, today: Date, calendar: Calendar = .current) -> String {
        if habit.isPaused(on: today, calendar: calendar) { return "Paused" }
        let streaks = habit.streaks(today: today, calendar: calendar)
        let streak = streaks.current
        switch streaks.unit {
        case .day:
            return streak == 0 ? "No streak yet" : "\(streak)-day streak"
        case .week:
            let week = streaks.thisWeek
            let progress = "\(week.done)/\(week.target) this week"
            return streak == 0 ? progress : "\(streak)-week streak · \(progress)"
        }
    }

    /// Widget'ta sayının yanındaki kısa birim: haftalıkta "wk", duraklatılmışsa "paused".
    static func shortUnit(for habit: Habit, today: Date, calendar: Calendar = .current) -> String? {
        if habit.isPaused(on: today, calendar: calendar) { return "paused" }
        return habit.goal.isWeekly ? "wk" : nil
    }

    /// VoiceOver: "Running, 4-week streak".
    static func accessibility(for habit: Habit, today: Date, calendar: Calendar = .current) -> String {
        let streaks = habit.streaks(today: today, calendar: calendar)
        let unit = streaks.unit == .week ? "week" : "day"
        let paused = habit.isPaused(on: today, calendar: calendar) ? ", paused" : ""
        return "\(habit.name), \(streaks.current)-\(unit) streak\(paused)"
    }
}
