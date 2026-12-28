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
    var completions: Set<Date>
    
    init(id: UUID = UUID(), name: String, details: String = "", icon: String, color: HabitColor, createdAt: Date = .now, completions: Set<Date> = []) {
        self.id = id
        self.name = name
        self.details = details
        self.icon = icon
        self.color = color
        self.createdAt = createdAt
        self.completions = completions
    }
    
    func isCompleted(on date: Date, calendar: Calendar = .current) -> Bool {
        completions.contains(calendar.startOfDay(for: date))
    }
    
    func currentStreak(today: Date = .now, calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: today)
        
        if !completions.contains(day) {
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        
        var streak = 0
        
        while completions.contains(day) {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        
        return streak
    }
    
    func longestStreak(calendar: Calendar = .current) -> Int {
        let days = Set(completions.map { calendar.startOfDay(for: $0) }).sorted()
        var longest = 0
        var current = 0
        var previous: Date?

        for day in days {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == day {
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
    func trackingStart(today: Date = .now, calendar: Calendar = .current) -> Date {
        let todayStart = calendar.startOfDay(for: today)
        let earliestPast = completions.map { calendar.startOfDay(for: $0) }.filter { $0 <= todayStart }.min()
        return min(calendar.startOfDay(for: createdAt), earliestPast ?? todayStart, todayStart)
    }

    /// Tamamlanan gün / takip edilen gün. 0...1 arası.
    func completionRate(today: Date = .now, calendar: Calendar = .current) -> Double {
        rate(from: trackingStart(today: today, calendar: calendar), through: today, calendar: calendar)
    }

    /// Verilen tarihin ayında, takip başladıktan bugüne kadar geçen günlerdeki oran.
    /// Takip başlamadan önceki ya da gelecekteki bir ay için 0.
    func completionRate(inMonthOf month: Date, today: Date = .now, calendar: Calendar = .current) -> Double {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) else { return 0 }
        let start = max(interval.start, trackingStart(today: today, calendar: calendar))
        let end = min(lastDay, calendar.startOfDay(for: today))
        guard start <= end else { return 0 }
        return rate(from: start, through: end, calendar: calendar)
    }

    private func rate(from start: Date, through end: Date, calendar: Calendar) -> Double {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        let done = Set(completions.map { calendar.startOfDay(for: $0) }).filter { $0 >= first && $0 <= last }
        let trackedDays = (calendar.dateComponents([.day], from: first, to: last).day ?? 0) + 1
        return min(1, Double(done.count) / Double(max(trackedDays, 1)))
    }

    mutating func toggleCompletion(on date: Date, calendar: Calendar = .current){
        let day = calendar.startOfDay(for: date)
        if completions.contains(day) {
            completions.remove(day)
        } else {
            completions.insert(day)
        }
    }
}
