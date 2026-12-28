//
//  FormSaveTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Form Save Keeps Check-ins", .serialized)
struct FormSaveTests {
    @Test("Days marked and unmarked elsewhere while the form is open survive saving the form")
    func keepsWidgetCheckIns() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "FormSave-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "HabitKit.store")

        // Uygulama ve widget aynı dosyayı ayrı container'larla açıyor.
        let app = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))
        let widget = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))

        let twoDaysAgo = Calendar.current.date(byAdding: .day, value: -2, to: .now)!
        let habit = Habit(name: "Run", icon: "figure.run", color: .green,
                          createdAt: Calendar.current.date(byAdding: .day, value: -10, to: .now)!,
                          completions: [twoDaysAgo])
        try await app.saveHabit(habit)

        // Form, o anki kopyayla açılıyor.
        let opened = try #require(try await app.fetchHabits().first)
        let useCase = AddHabitUseCase(repository: app, entitlements: FakeEntitlementService())
        let form = HabitFormViewModel(mode: .edit(opened), repository: app, addHabitUseCase: useCase,
                                      permission: FakeNotificationPermission())

        // Form açıkken widget bugünü işaretliyor, iki gün öncesinin işaretini kaldırıyor, duraklatma da yazılıyor.
        try await widget.toggleCompletion(id: habit.id, on: .now)
        try await widget.toggleCompletion(id: habit.id, on: twoDaysAgo)
        let pause = PausePeriod(start: CalendarDay.today().adding(days: 1), end: nil)
        try await widget.setPauses([pause], id: habit.id)

        form.name = "Run 5 km"
        form.isWeekly = true
        #expect(await form.save())

        let saved = try #require(try await app.fetchHabits().first)
        #expect(saved.name == "Run 5 km")
        #expect(saved.goal == .timesPerWeek(3))
        #expect(saved.completedDays == [CalendarDay.today()])
        #expect(saved.pauses == [pause])
    }

    @Test("A new habit is still saved with everything")
    func newHabitSavesAll() async throws {
        let repository = SwiftDataHabitRepository(container: try HabitStore.makeInMemoryContainer())
        let habit = Habit(name: "Run", icon: "star", color: .green, completedDays: [CalendarDay.today()],
                          goal: .timesPerWeek(2), pauses: [PausePeriod(start: CalendarDay.today(), end: nil)])
        try await repository.saveHabit(habit)
        let saved = try #require(try await repository.fetchHabits().first)
        #expect(saved.completedDays == habit.completedDays)
        #expect(saved.pauses == habit.pauses)
        #expect(saved.goal == habit.goal)
    }
}
