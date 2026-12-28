//
//  SwiftDataKilimRepository.swift
//  HabitKit
//

import Foundation
import SwiftData

@MainActor
final class SwiftDataKilimRepository: KilimRepository {
    private let container: ModelContainer

    init(container: ModelContainer) {
        self.container = container
    }

    func fetchWeeks() async throws -> [KilimWeek] {
        try ModelContext(container).fetch(FetchDescriptor<KilimWeekEntity>()).compactMap { entity in
            guard let start = CalendarDay(string: entity.weekStart),
                  entity.wovenCells.count == KilimPattern.rows else { return nil }
            return KilimWeek(weekStart: start, patternID: entity.patternID, rows: entity.wovenCells)
        }
    }

    func saveWeeks(_ weeks: [KilimWeek]) async throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let existing = try context.fetch(FetchDescriptor<KilimWeekEntity>())
        for week in weeks {
            let key = week.weekStart.string
            if let entity = existing.first(where: { $0.weekStart == key }) {
                entity.wovenCells = week.rows
            } else {
                context.insert(KilimWeekEntity(weekStart: key, patternID: week.patternID, wovenCells: week.rows))
            }
        }
        try context.save()
    }
}
