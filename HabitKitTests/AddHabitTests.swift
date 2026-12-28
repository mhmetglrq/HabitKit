//
//  AddHabitTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Add Habit")
struct AddHabitTests {

    private func makeHabits(_ count: Int) -> [Habit] {
        (0..<count).map { Habit(name: "Habit \($0)", icon: "star.fill", color: .blue) }
    }

    private func makeFormViewModel(
        mode: HabitFormViewModel.Mode = .create,
        repository: FakeHabitRepository,
        isPro: Bool = false
    ) -> HabitFormViewModel {
        let useCase = AddHabitUseCase(
            repository: repository,
            entitlements: FakeEntitlementService(isPro: isPro)
        )
        return HabitFormViewModel(mode: mode, repository: repository, addHabitUseCase: useCase)
    }

    @Test("Add is rejected at free limit")
    func addRejectedAtLimit() async {
        let repository = FakeHabitRepository(habits: makeHabits(3))
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService())

        await #expect(throws: HabitLimitError.limitReached) {
            try await useCase.add(Habit(name: "Fourth", icon: "star.fill", color: .red))
        }
        #expect(repository.storedHabits.count == 3)
    }

    @Test("Pro user can add beyond free limit")
    func proCanAddBeyondLimit() async throws {
        let repository = FakeHabitRepository(habits: makeHabits(3))
        let useCase = AddHabitUseCase(
            repository: repository,
            entitlements: FakeEntitlementService(isPro: true)
        )

        try await useCase.add(Habit(name: "Fourth", icon: "star.fill", color: .red))

        #expect(repository.storedHabits.count == 4)
    }

    @Test("Form cannot save an empty name")
    func formRequiresName() async {
        let repository = FakeHabitRepository()
        let viewModel = makeFormViewModel(repository: repository)
        viewModel.name = "   "

        #expect(viewModel.canSave == false)
        #expect(await viewModel.save() == false)
        #expect(repository.storedHabits.isEmpty)
    }

    @Test("Form creates habit with trimmed values")
    func formCreatesHabit() async {
        let repository = FakeHabitRepository()
        let viewModel = makeFormViewModel(repository: repository)
        viewModel.name = "  Running "
        viewModel.details = " 5 km "
        viewModel.icon = "figure.run"
        viewModel.color = .green

        #expect(await viewModel.save())
        #expect(repository.storedHabits.first?.name == "Running")
        #expect(repository.storedHabits.first?.details == "5 km")
        #expect(repository.storedHabits.first?.color == .green)
    }

    @Test("Form reports limit when free plan is full")
    func formReportsLimit() async {
        let repository = FakeHabitRepository(habits: makeHabits(3))
        let viewModel = makeFormViewModel(repository: repository)
        viewModel.name = "Fourth"

        #expect(await viewModel.save() == false)
        #expect(viewModel.limitReached)
        #expect(repository.storedHabits.count == 3)
    }

    @Test("Editing keeps id, creation date and completions")
    func editingKeepsHistory() async throws {
        let yesterday = try #require(Calendar.current.date(byAdding: .day, value: -1, to: .now))
        var original = Habit(name: "Read", icon: "book.fill", color: .orange,
                             createdAt: .distantPast)
        original.toggleCompletion(on: yesterday)
        // Limit dolu olsa bile düzenleme engellenmemeli.
        let repository = FakeHabitRepository(habits: [original] + makeHabits(2))
        let viewModel = makeFormViewModel(mode: .edit(original), repository: repository)
        viewModel.name = "Read 20 pages"

        #expect(await viewModel.save())

        let saved = try #require(repository.storedHabits.first { $0.id == original.id })
        #expect(saved.name == "Read 20 pages")
        #expect(saved.createdAt == original.createdAt)
        #expect(saved.isCompleted(on: yesterday))
        #expect(repository.storedHabits.count == 3)
    }

    @Test("New habit shows only the featured icons")
    func featuredIconsForNewHabit() {
        let viewModel = makeFormViewModel(repository: FakeHabitRepository())

        #expect(viewModel.featuredSymbols == HabitSymbols.featured)
        #expect(viewModel.featuredSymbols.contains(viewModel.icon))
        #expect(viewModel.showsAllIcons == false)
    }

    @Test("Editing a habit with a hidden icon starts expanded")
    func hiddenIconStartsExpanded() {
        let habit = Habit(name: "Walk", icon: "figure.walk", color: .green)
        let viewModel = makeFormViewModel(mode: .edit(habit), repository: FakeHabitRepository(habits: [habit]))

        #expect(viewModel.showsAllIcons)
        #expect(viewModel.featuredSymbols == HabitSymbols.featured)
    }

    @Test("Unknown icon is added to the front of the featured icons")
    func unknownIconIsKept() {
        let habit = Habit(name: "Swim", icon: "figure.pool.swim", color: .blue)
        let viewModel = makeFormViewModel(mode: .edit(habit), repository: FakeHabitRepository(habits: [habit]))

        #expect(viewModel.featuredSymbols.first == "figure.pool.swim")
        #expect(viewModel.showsAllIcons == false)

        viewModel.icon = "moon.fill"
        #expect(viewModel.featuredSymbols.first == "figure.pool.swim")
    }

    @Test("Icon list keeps every symbol once")
    func iconListHasNoDuplicates() {
        #expect(Set(HabitSymbols.all).count == HabitSymbols.all.count)
        #expect(HabitSymbols.featured.count == 12)
    }
}
