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
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        
        return try makeContext().fetch(descriptor).map { $0.toDomain() }
    }
    
    func saveHabit(_ habit: Habit) async throws {
        let context = makeContext()
        if let entity = try entity(id: habit.id, in: context) {
            entity.update(from:habit)
        } else {
            let entity = HabitEntity(from: habit)
            // Yeni alışkanlık listenin sonuna.
            entity.sortOrder = try nextSortOrder(in: context)
            context.insert(entity)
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
        
        var days = entity.days
        let day = CalendarDay(date, timeZone: calendar.timeZone)
        if days.contains(day) {
            days.remove(day)
        } else {
            days.insert(day)
        }
        entity.completionDays = days.sorted().map(\.string)
        entity.daysMigrated = true
        try context.save()
    }
    
    func setPauses(_ pauses: [PausePeriod], id: UUID) async throws {
        let context = makeContext()
        guard let entity = try entity(id: id, in: context) else { return }
        entity.setPauses(pauses)
        try context.save()
    }

    func reorderHabits(_ ids: [UUID]) async throws {
        let context = makeContext()
        let entities = try context.fetch(FetchDescriptor<HabitEntity>())
        let rank = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        for entity in entities {
            if let index = rank[entity.id] { entity.sortOrder = index }
        }
        try context.save()
    }

    func setArchived(_ day: CalendarDay?, pauses: [PausePeriod], id: UUID) async throws {
        let context = makeContext()
        guard let entity = try entity(id: id, in: context) else { return }
        if day == nil && !entity.archivedDay.isEmpty {
            entity.sortOrder = try nextSortOrder(in: context)
        }
        entity.archivedDay = day?.string ?? ""
        entity.setPauses(pauses)
        try context.save()
    }

    private func nextSortOrder(in context: ModelContext) throws -> Int {
        var descriptor = FetchDescriptor<HabitEntity>(sortBy: [SortDescriptor(\.sortOrder, order: .reverse)])
        descriptor.fetchLimit = 1
        return (try context.fetch(descriptor).first?.sortOrder ?? -1) + 1
    }

    private func entity(id: UUID, in context: ModelContext) throws -> HabitEntity? {
        var descriptor = FetchDescriptor<HabitEntity>(
            predicate: #Predicate{ $0.id == id }
        )
        
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
    
}
