//
//  ArchiveAndOrderTests.swift
//  HabitKitTests
//

import Foundation
import SwiftData
import Testing
@testable import HabitKit

private let monday = 2
/// 31 Aralık 2026 perşembe; hafta 28 Aralık pazartesi başlıyor.
private let thursday = CalendarDay(year: 2026, month: 12, day: 31)
private let weekStart = CalendarDay(year: 2026, month: 12, day: 28)

private func everyDay(_ name: String, from start: CalendarDay, through end: CalendarDay) -> Habit {
    let days = (0...start.days(to: end)).map { start.adding(days: $0) }
    return Habit(name: name, icon: "star", color: .green, createdAt: start.date(), completedDays: Set(days))
}

@MainActor
@Suite("Archive")
struct ArchiveTests {

    @Test("Archived habit is not expected from the archive day on; earlier days don't change")
    func expectationStopsAtArchiveDay() {
        var run = everyDay("Run", from: weekStart.adding(days: -14), through: weekStart.adding(days: 1))
        let before = StreakCalculator(habit: run, today: thursday, firstWeekday: monday)
        run.archive(on: weekStart.adding(days: 2))
        let after = StreakCalculator(habit: run, today: thursday, firstWeekday: monday)

        #expect(after.isExpected(on: weekStart.adding(days: 1)) == before.isExpected(on: weekStart.adding(days: 1)))
        #expect(after.isExpected(on: weekStart.adding(days: 2)) == false)
        #expect(after.isExpected(on: thursday) == false)
        #expect(after.current == before.current)
        #expect(after.longest == before.longest)
    }

    @Test("This week's kilim keeps the archived habit's rows before the archive day")
    func currentKilimUnchanged() {
        let run = everyDay("Run", from: weekStart.adding(days: -7), through: weekStart.adding(days: 2))
        let read = everyDay("Read", from: weekStart.adding(days: -7), through: thursday)
        let before = KilimWeaver.week(starting: weekStart, habits: [run, read], today: thursday, firstWeekday: monday)
        var archived = run
        archived.archive(on: weekStart.adding(days: 3))
        let after = KilimWeaver.week(starting: weekStart, habits: [archived, read], today: thursday, firstWeekday: monday)

        #expect(Array(after.rows.prefix(3)) == Array(before.rows.prefix(3)))
        // Arşiv gününden sonra sadece Read bekleniyor ve yapılmış: satır dolu.
        #expect(after.rows[3] == KilimPattern.columns)
    }

    @Test("Past kilims stay the same after archiving")
    func pastKilimsUnchanged() {
        let lastWeek = weekStart.adding(days: -7)
        let run = everyDay("Run", from: lastWeek.adding(days: -7), through: lastWeek.adding(days: 6))
        let before = KilimArchive.missingWeeks(stored: [], habits: [run], today: thursday, firstWeekday: monday)
        var archived = run
        archived.archive(on: thursday)
        let after = KilimArchive.missingWeeks(stored: [], habits: [archived], today: thursday, firstWeekday: monday)
        #expect(after == before)
    }

    @Test("Restoring turns the archived days into a pause; the streak survives")
    func restoreKeepsHistory() {
        var run = everyDay("Run", from: weekStart.adding(days: -14), through: weekStart)
        let streak = run.streaks(today: weekStart.date().addingTimeInterval(3600)).current
        run.archive(on: weekStart.adding(days: 1))
        run.restore(on: thursday)

        #expect(!run.isArchived)
        #expect(run.pauses == [PausePeriod(start: weekStart.adding(days: 1), end: thursday)])
        let calculator = StreakCalculator(habit: run, today: thursday, firstWeekday: monday)
        #expect(calculator.current == streak)
        #expect(calculator.isExpected(on: thursday))
    }

    @Test("Restoring on the archive day leaves no pause; an own open pause stays")
    func restoreEdgeCases() {
        var sameDay = everyDay("Run", from: weekStart, through: weekStart)
        sameDay.archive(on: thursday)
        sameDay.restore(on: thursday)
        #expect(sameDay.pauses.isEmpty)

        var paused = everyDay("Read", from: weekStart, through: weekStart)
        paused.pause(on: weekStart.adding(days: 1))
        paused.archive(on: weekStart.adding(days: 2))
        paused.restore(on: thursday)
        #expect(paused.pauses == [PausePeriod(start: weekStart.adding(days: 1), end: nil)])
    }

    @Test("No reminders for an archived habit")
    func noReminders() {
        let reminder = Reminder(minutesOfDay: 23 * 60, weekdayMask: 0b111_1111)
        var run = Habit(name: "Run", icon: "star", color: .green, createdAt: weekStart.date(), reminder: reminder)
        let now = thursday.date().addingTimeInterval(8 * 3600)
        #expect(!ReminderPlanner.plan(habits: [run], now: now, timeZone: .current, firstWeekday: monday).isEmpty)
        run.archive(on: thursday)
        #expect(ReminderPlanner.plan(habits: [run], now: now, timeZone: .current, firstWeekday: monday).isEmpty)
    }

    @Test("Archived habits don't count toward the free limit; restoring checks it")
    func freeLimit() async throws {
        var archived = Habit(name: "Old", icon: "star", color: .red)
        archived.archive(on: thursday)
        let active = (0..<3).map { Habit(name: "Habit \($0)", icon: "star", color: .blue) }
        let repository = FakeHabitRepository(habits: [archived] + active.prefix(2))
        let entitlements = FakeEntitlementService()
        let add = AddHabitUseCase(repository: repository, entitlements: entitlements)
        let useCase = ArchiveHabitUseCase(repository: repository, addHabitUseCase: add)

        try await add.add(active[2])
        #expect(repository.storedHabits.count == 4)

        await #expect(throws: HabitLimitError.limitReached) { try await useCase.restore(archived) }
        #expect(repository.storedHabits.first { $0.id == archived.id }?.isArchived == true)

        entitlements.isPro = true
        try await useCase.restore(archived)
        #expect(repository.storedHabits.last?.id == archived.id)
        #expect(repository.storedHabits.last?.isArchived == false)
    }

    @Test("List hides archived habits, keeps them for the kilim and restores to the end")
    func listViewModel() async throws {
        let habits = (0..<3).map { everyDay("Habit \($0)", from: weekStart, through: thursday) }
        let repository = FakeHabitRepository(habits: habits)
        let add = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService())
        let viewModel = HabitListViewModel(repository: repository, addHabitUseCase: add)
        await viewModel.load()
        let kilim = viewModel.currentKilim
        #expect(!viewModel.canAddHabit)

        // Detay ekranı gibi: arşivle, liste yeniden okusun.
        try await ArchiveHabitUseCase(repository: repository, addHabitUseCase: add).archive(habits[0], now: thursday.date())
        await viewModel.load()

        #expect(viewModel.habits.map(\.id) == [habits[1].id, habits[2].id])
        #expect(viewModel.archivedHabits.map(\.id) == [habits[0].id])
        #expect(viewModel.canAddHabit)
        #expect(viewModel.currentKilim.rows.prefix(3) == kilim.rows.prefix(3))
        #expect(repository.storedHabits[0].isArchived)

        #expect(await viewModel.restore(habits[0]))
        #expect(viewModel.habits.map(\.id) == [habits[1].id, habits[2].id, habits[0].id])
        await viewModel.load()
        #expect(viewModel.habits.map(\.id) == [habits[1].id, habits[2].id, habits[0].id])
    }

    @Test("Deleting from the archive removes the habit for good")
    func permanentDelete() async throws {
        var old = Habit(name: "Old", icon: "star", color: .red)
        old.archive(on: thursday)
        let repository = FakeHabitRepository(habits: [old])
        let viewModel = HabitListViewModel(repository: repository, addHabitUseCase: AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService()))
        await viewModel.load()
        await viewModel.delete(old)
        #expect(viewModel.archivedHabits.isEmpty)
        #expect(repository.storedHabits.isEmpty)
    }
}

@MainActor
@Suite("Order")
struct OrderTests {

    @Test("Dragging moves the card; dropping saves the order")
    func dragAndDrop() async throws {
        let habits = (0..<3).map { Habit(name: "Habit \($0)", icon: "star", color: .blue) }
        let repository = FakeHabitRepository(habits: habits)
        let viewModel = HabitListViewModel(repository: repository, addHabitUseCase: AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService(isPro: true)))
        await viewModel.load()

        viewModel.move(habits[2].id, to: habits[0].id)
        #expect(viewModel.habits.map(\.name) == ["Habit 2", "Habit 0", "Habit 1"])
        #expect(repository.storedHabits.map(\.name) == ["Habit 0", "Habit 1", "Habit 2"])

        await viewModel.saveOrder()
        #expect(repository.storedHabits.map(\.name) == ["Habit 2", "Habit 0", "Habit 1"])

        await viewModel.move(habits[2], by: 1)
        #expect(repository.storedHabits.map(\.name) == ["Habit 0", "Habit 2", "Habit 1"])
    }

    @Test("SwiftData keeps the order; new and restored habits go to the end")
    func repositoryOrder() async throws {
        let repository = SwiftDataHabitRepository(container: try HabitStore.makeInMemoryContainer())
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        let habits = (0..<3).map { Habit(name: "Habit \($0)", icon: "star", color: .blue, createdAt: base.addingTimeInterval(Double($0))) }
        for habit in habits { try await repository.saveHabit(habit) }

        try await repository.reorderHabits([habits[2].id, habits[0].id, habits[1].id])
        let fresh = Habit(name: "New", icon: "star", color: .red, createdAt: base)
        try await repository.saveHabit(fresh)
        #expect(try await repository.fetchHabits().map(\.name) == ["Habit 2", "Habit 0", "Habit 1", "New"])

        try await repository.setArchived(thursday, pauses: [], id: habits[2].id)
        try await repository.reorderHabits([habits[1].id, habits[0].id, fresh.id])
        try await repository.setArchived(nil, pauses: [], id: habits[2].id)
        #expect(try await repository.fetchHabits().map(\.name) == ["Habit 1", "Habit 0", "New", "Habit 2"])
    }
}
