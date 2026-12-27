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

    /// Tamamlanan gün / takip edilen gün. 0...1 arası.
    func completionRate(today: Date = .now, calendar: Calendar = .current) -> Double {
        let todayStart = calendar.startOfDay(for: today)
        // Gelecek tarihler (ör. saat dilimi değişimi) oranı şişirmesin.
        let pastDays = Set(completions.map { calendar.startOfDay(for: $0) }.filter { $0 <= todayStart })

        // NEDEN en erken gün? Kullanıcı oluşturmadan önceki günleri de işaretleyebiliyor;
        // başlangıcı sadece createdAt alsaydık oran 1'i geçebilirdi.
        let start = min(
            calendar.startOfDay(for: createdAt),
            pastDays.min() ?? todayStart,
            todayStart
        )
        let trackedDays = (calendar.dateComponents([.day], from: start, to: todayStart).day ?? 0) + 1

        return min(1, Double(pastDays.count) / Double(max(trackedDays, 1)))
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
