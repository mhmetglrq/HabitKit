//
//  SyncRemindersUseCase.swift
//  HabitKit
//

import Foundation

/// Bekleyen hatırlatıcıları plana göre günceller: fazlaları siler, eksik ya da değişmiş olanları kurar.
@MainActor
final class SyncRemindersUseCase {
    struct Changes: Equatable {
        var scheduled: [String] = []
        var cancelled: [String] = []
        var removedDelivered: [String] = []
    }

    private let repository: HabitRepository
    private let scheduler: ReminderScheduling
    private let now: () -> Date
    private let timeZone: () -> TimeZone
    private var running: Task<Changes, Never>?

    init(repository: HabitRepository, scheduler: ReminderScheduling,
         now: @escaping () -> Date = { .now }, timeZone: @escaping () -> TimeZone = { .current }) {
        self.repository = repository
        self.scheduler = scheduler
        self.now = now
        self.timeZone = timeZone
    }

    // NEDEN sırayla? Açılış, yazma ve öne gelme aynı anda tetikleyebilir; iki eşitleme iç içe
    // geçerse biri diğerinin az önce kurduğunu eski listeye göre silebilirdi.
    @discardableResult
    func sync() async -> Changes {
        let previous = running
        let task = Task { [weak self] () -> Changes in
            _ = await previous?.value
            guard let self else { return Changes() }
            return await self.performSync()
        }
        running = task
        return await task.value
    }

    private func performSync() async -> Changes {
        // Okunamazsa hiçbir şeye dokunma: boş listeye göre bütün hatırlatıcılar silinirdi.
        guard let habits = try? await repository.fetchHabits() else { return Changes() }
        let planned = ReminderPlanner.plan(habits: habits, now: now(), timeZone: timeZone())
        let pending = await scheduler.pendingReminders()

        var changes = Changes()
        let plannedIDs = Set(planned.map(\.id))
        changes.cancelled = pending.keys.filter { !plannedIDs.contains($0) }.sorted()
        let toSchedule = planned.filter { pending[$0.id] != $0.signature }
        changes.scheduled = toSchedule.map(\.id)

        // Yapılmış alışkanlığın bildirim merkezinde duran bildirimi de kalkar.
        let doneIDs = Set(habits.flatMap { habit in
            habit.completedDays.map { ReminderPlanner.id(habitID: habit.id, day: $0) }
        })
        changes.removedDelivered = await scheduler.deliveredReminderIDs().filter(doneIDs.contains).sorted()

        if !changes.cancelled.isEmpty { await scheduler.cancelPending(ids: changes.cancelled) }
        if !toSchedule.isEmpty { await scheduler.schedule(toSchedule) }
        if !changes.removedDelivered.isEmpty { await scheduler.removeDelivered(ids: changes.removedDelivered) }
        return changes
    }
}
