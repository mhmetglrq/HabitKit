//
//  HabitKitTests.swift
//  HabitKitTests
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Habit Repository")
struct HabitKitTests {

    @Test("Saved habit can be fetched back")
    func savedHabitCanBeFetched() async  throws {
        let container = AppContainer(inMemory: true)
        let repo = container.habitRepository
        
        try await repo.saveHabit(Habit(name: "Running",  icon: "figure.run", color: .green))
        let habits = try await repo.fetchHabits()
        
        #expect(habits.count == 1)
        #expect(habits.first?.name == "Running")
    }

    @Test("Saving an existing habit updates it instead of duplicating")
    func savingExistingHabitUpdatesIt()  async throws {
        let container = AppContainer(inMemory: true)
        let repo = container.habitRepository
        
        var habit = Habit(name: "Reading", icon: "book.fill", color: .orange)
        try await repo.saveHabit(habit)
        
        habit.name = "Reading 20 pages"
        try await repo.saveHabit(habit)
        
        let habits = try await repo.fetchHabits()
        
        #expect(habits.count == 1)
        #expect(habits.first?.name == "Reading 20 pages")
    }
    
    @Test("Toggling twice removes the completion")
    func togglingTwiceRemoveCompletion() async throws {
        let container = AppContainer(inMemory: true)
        let repo = container.habitRepository
        let habit = Habit(name: "Reading", icon: "book.fill", color: .orange)
        try await repo.saveHabit(habit)
        
        try await repo.toggleCompletion(id: habit.id, on: .now)
        #expect(try await repo.fetchHabits().first?.isCompleted(on: .now) == true)
        
        try await repo.toggleCompletion(id: habit.id, on: .now)
        #expect(try await repo.fetchHabits().first?.isCompleted(on: .now) == false)
    }
    
    @Test("Delete habit is no longer returned")
    func deleteHabitIsRemoved() async throws {
        let container = AppContainer(inMemory: true)
        let repo = container.habitRepository
        let habit = Habit(name: "Reading", icon: "book.fill", color: .orange)
        try await repo.saveHabit(habit)
        #expect(try await repo.fetchHabits().count == 1)

        try await repo.deleteHabit(id: habit.id)
        #expect(try await repo.fetchHabits().isEmpty)
    }
}

@Suite("Habit Streak")
struct HabitStreak {
    
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }
    
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 13))!
    }
    
    private func daysAgo(_ offsets: [Int]) -> Set<Date> {
        Set(offsets.map { calendar.date(byAdding: .day, value: -$0, to: today)! })
    }
    
        // Dün, 2 ve 3 gün önce yapılmış; bugün henüz yapılmamış → seri 3 olmalı.
    @Test("Streak is not broken if today is not completed yet")
    func streakSurvivesIncompleteToday() {
        let habit = Habit(name: "Water", icon: "drop.fill", color: .blue,
                          completions: daysAgo([1, 2, 3]))
        
        #expect(habit.currentStreak(today: today, calendar: calendar) == 3)
    }
    
    @Test("Streak includes today when completed")
    func streakIncludesToday() {
        let habit = Habit(name: "Water", icon: "drop.fill", color: .blue,
                          completions: daysAgo([0, 1, 2]))
        
        #expect(habit.currentStreak(today: today, calendar: calendar) == 3)
    }
    
        // 2 gün önce eksik → sadece bugün ve dün sayılır.
    @Test("A missed day breaks the streak")
    func missedDayBreaksStreak() {
        let habit = Habit(name: "Water", icon: "drop.fill", color: .blue,
                          completions: daysAgo([0, 1, 3, 4]))
        
        #expect(habit.currentStreak(today: today, calendar: calendar) == 2)
    }
    
    @Test("Streak is zero with no completions")
    func emptyStreakIsZero() {
        let habit = Habit(name: "Water", icon: "drop.fill", color: .blue)
        
        #expect(habit.currentStreak(today: today, calendar: calendar) == 0)
    }
}
