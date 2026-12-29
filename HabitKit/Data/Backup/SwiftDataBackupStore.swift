//
//  SwiftDataBackupStore.swift
//  HabitKit
//

import Foundation
import SwiftData

@MainActor
final class SwiftDataBackupStore: BackupStore {
    private let container: ModelContainer

    init(container: ModelContainer) {
        self.container = container
    }

    func snapshot(now: Date) async throws -> BackupDocument {
        let habits = try await SwiftDataHabitRepository(container: container).fetchHabits()
        let kilims = try await SwiftDataKilimRepository(container: container).fetchWeeks()
        return BackupDocument(exportedAt: now, habits: habits, kilims: kilims)
    }

    func plan(for document: BackupDocument) async throws -> BackupImportPlan {
        let habits = try await SwiftDataHabitRepository(container: container).fetchHabits()
        let weeks = try ModelContext(container).fetch(FetchDescriptor<KilimWeekEntity>())
            .compactMap { CalendarDay(string: $0.weekStart) }
        return BackupImportPlan(document: document, existingHabits: habits, existingKilimWeeks: weeks)
    }

    // NEDEN tek context ve tek save? Yarıda kalan bir içe aktarma bazı alışkanlıkları ekleyip
    // bazılarını eklememiş olmasın.
    func apply(_ plan: BackupImportPlan) async throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let entities = try context.fetch(FetchDescriptor<HabitEntity>())
        var nextOrder = (entities.map(\.sortOrder).max() ?? -1) + 1

        for (id, days) in plan.addedDays {
            guard let entity = entities.first(where: { $0.id == id }) else { continue }
            entity.completionDays = entity.days.union(days).sorted().map(\.string)
            entity.daysMigrated = true
        }
        for habit in plan.newHabits where !entities.contains(where: { $0.id == habit.id }) {
            let entity = HabitEntity(from: habit)
            entity.sortOrder = nextOrder
            nextOrder += 1
            context.insert(entity)
        }
        let storedWeeks = Set(try context.fetch(FetchDescriptor<KilimWeekEntity>()).map(\.weekStart))
        for week in plan.newKilims where !storedWeeks.contains(week.weekStart.string) {
            context.insert(KilimWeekEntity(weekStart: week.weekStart.string, patternID: week.patternID, wovenCells: week.rows))
        }
        try context.save()
    }
}
