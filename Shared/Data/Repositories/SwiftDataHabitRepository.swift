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
    
    private let context: ModelContext
    private let calendar: Calendar
    
    init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
    }
    
    func fetchHabits() async throws -> [Habit] {
        let descriptor = FetchDescriptor<HabitEntity>(
            sortBy: [SortDescriptor(\.createdAt)]
        )
        
        return try context.fetch(descriptor).map{ $0.toDomain() }
    }
    
    func saveHabit(_ habit: Habit) async throws {
        if let entity = try entity(id: habit.id) {
            entity.update(from:habit)
        } else {
            context.insert(HabitEntity(from: habit))
        }
        
        try context.save()
    }
    
    func deleteHabit(id: UUID) async throws {
        guard let entity = try entity(id: id) else { return }
        context.delete(entity)
        try context.save()
    }
    
    func toggleCompletion(id: UUID, on date: Date) async throws {
        guard let entity = try entity(id: id ) else { return }
        
        let day = calendar.startOfDay(for: date)
        
        if let index = entity.completionDates.firstIndex(of: day) {
            entity.completionDates.remove(at: index)
        } else {
            entity.completionDates.append(day)
        }
        try context.save()
    }
    
    private func entity(id: UUID) throws -> HabitEntity? {
        var descriptor = FetchDescriptor<HabitEntity>(
            predicate: #Predicate{ $0.id == id }
        )
        
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
    
}
