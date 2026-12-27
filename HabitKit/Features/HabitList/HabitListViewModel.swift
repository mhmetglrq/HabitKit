//
//  HabitListViewModel.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
import Observation

@MainActor
@Observable
final class HabitListViewModel {
    static let freeHabitLimit = 3
    
    private(set) var habits : [Habit] = []
    private(set) var isLoading = false
    
    var errorMessage: String?
    
    var isPro: Bool = false
    
    private let repository : HabitRepository
    
    init(repository: HabitRepository) {
        self.repository = repository
    }
    
    var canAddHabit: Bool {
        isPro || habits.count < Self.freeHabitLimit
    }
    
    var todayProgress: Double {
        lifeIntensity(on: .now)
    }
    
    func lifeIntensity(on date: Date) -> Double {
        guard !habits.isEmpty else {return 0}
        let done = habits.filter { $0.isCompleted(on: date)}.count
        return Double(done) / Double(habits.count)
    }
    
    func load() async {
        isLoading = true
        
        defer {
            isLoading = false
        }
        
        do {
            habits = try await repository.fetchHabits()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func toggleToday(_ habit: Habit) async {
        guard let index = habits.firstIndex(where: { $0.id == habit.id}) else { return }
        
        let original = habits[index]
        
        do {
            try await repository.toggleCompletion(id: original.id, on: .now)
            
        } catch {
            if let i = habits.firstIndex(where: { $0.id == habit.id}) {
                habits[i] = original
            }
            errorMessage = error.localizedDescription
        }
    }
    
    func delete(_ habit: Habit) async {
        let backup = habits
        habits.removeAll { $0.id == habit.id}
        
        do {
            try await repository.deleteHabit(id: habit.id)
        } catch {
            habits = backup
            errorMessage = error.localizedDescription
        }
    }
}
