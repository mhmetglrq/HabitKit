//
//  HabitRepository.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation
import SwiftData

@MainActor
final class SwiftDataHabitRepository: HabitRepository {
    
    private let container: ModelContainer
    private let calendar: Calendar

    init(container: ModelContainer, calendar: Calendar = .current) {
        self.container = container
        self.calendar = calendar
    }

    // NEDEN her işlemde yeni context? Widget aynı store'a başka bir süreçten yazıyor. Uzun ömürlü
    // bir context önbelleğindeki eski değerleri döndürür; taze context diskteki son hali okur.
    private func makeContext() -> ModelContext {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }
    
    func fetchHabits() async throws -> [Habit] {
        let descriptor = FetchDescriptor<HabitEntity>(
            sortBy: [SortDescriptor(\.createdAt)]
        )
        
        return try makeContext().fetch(descriptor).map { $0.toDomain() }
    }
    
    func saveHabit(_ habit: Habit) async throws {
        let context = makeContext()
        if let entity = try entity(id: habit.id, in: context) {
            entity.update(from:habit)
        } else {
            context.insert(HabitEntity(from: habit))
        }
        
        try context.save()
    }
    
    func deleteHabit(id: UUID) async throws {
        let context = makeContext()
        guard let entity = try entity(id: id, in: context) else { return }
        context.delete(entity)
        try context.save()
    }
    
    func toggleCompletion(id: UUID, on date: Date) async throws {
        let context = makeContext()
        guard let entity = try entity(id: id, in: context) else { return }
        
        let day = calendar.startOfDay(for: date)
        
        if let index = entity.completionDates.firstIndex(of: day) {
            entity.completionDates.remove(at: index)
        } else {
            entity.completionDates.append(day)
        }
        try context.save()
    }
    
    private func entity(id: UUID, in context: ModelContext) throws -> HabitEntity? {
        var descriptor = FetchDescriptor<HabitEntity>(
            predicate: #Predicate{ $0.id == id }
        )
        
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
    
}
