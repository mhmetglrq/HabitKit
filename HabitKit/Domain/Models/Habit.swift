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
    
    mutating func toggleCompletion(on date: Date, calendar: Calendar = .current){
        let day = calendar.startOfDay(for: date)
        if completions.contains(day) {
            completions.remove(day)
        } else {
            completions.insert(day)
        }
    }
}
