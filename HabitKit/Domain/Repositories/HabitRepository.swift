//
//  HabitRepository.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation


@MainActor
protocol HabitRepository {
    func fetchHabits() throws -> [Habit]
    
    func saveHabit(_ habit: Habit) throws
    
    func deleteHabit(id: UUID) throws
    
    func toggleCompletion(id: UUID, on date: Date) throws
}
