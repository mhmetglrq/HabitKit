//
//  HabitRepository.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation


@MainActor
protocol HabitRepository {
    func fetchHabits() async throws -> [Habit]
    
    func saveHabit(_ habit: Habit) async throws
    
    func deleteHabit(id: UUID) async throws
    
    func toggleCompletion(id: UUID, on date: Date) async throws
}
