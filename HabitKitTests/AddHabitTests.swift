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
        isPro: Bool = false,
        existingColors: [HabitColor] = []
    ) -> HabitFormViewModel {
        let useCase = AddHabitUseCase(
            repository: repository,
            entitlements: FakeEntitlementService(isPro: isPro)
        )
        return HabitFormViewModel(mode: mode, repository: repository, addHabitUseCase: useCase,
                                  permission: FakeNotificationPermission(), existingColors: existingColors)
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

    @Test("Pro off: a 4th habit is added, no limit")
    func proDisabledHasNoLimit() async throws {
        let repository = FakeHabitRepository(habits: makeHabits(3))
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService(), proEnabled: false)

        #expect(useCase.canAdd(currentCount: 3))
        #expect(!useCase.hasHabitLimit)
        try await useCase.add(Habit(name: "Fourth", icon: "star.fill", color: .red))
        #expect(repository.storedHabits.count == 4)
    }

    @Test("Pro off: list, form and restore never ask for the paywall")
    func proDisabledNoPaywall() async throws {
        var archived = Habit(name: "Old", icon: "star.fill", color: .red)
        archived.archive(on: CalendarDay(year: 2026, month: 12, day: 1))
        let repository = FakeHabitRepository(habits: makeHabits(3) + [archived])
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService(), proEnabled: false)
        let list = HabitListViewModel(repository: repository, addHabitUseCase: useCase)
        await list.load()
        #expect(list.canAddHabit)
        #expect(!list.hasHabitLimit)
        #expect(await list.restore(archived))

        let form = HabitFormViewModel(mode: .create, repository: repository, addHabitUseCase: useCase,
                                      permission: FakeNotificationPermission())
        form.name = "Fifth"
        #expect(await form.save())
        #expect(!form.limitReached)
    }

    @Test("Shipping config: Pro is off")
    func shippingConfig() {
        #expect(AppConfig.isProEnabled == false)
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

    @Test("Default color is the first unused color, starting with green")
    func defaultColorFirstUnused() {
        #expect(HabitColor.suggested(avoiding: []) == .green)
        #expect(HabitColor.suggested(avoiding: [.green, .purple]) == .blue)
        #expect(HabitColor.suggested(avoiding: [.green, .green, .blue]) == .purple)
    }

    @Test("Red is suggested last and every color is in the suggestion order once")
    func suggestionOrderEndsWithRed() {
        #expect(HabitColor.suggestionOrder.last == .red)
        #expect(Set(HabitColor.suggestionOrder) == Set(HabitColor.allCases))
        #expect(HabitColor.suggestionOrder.count == HabitColor.allCases.count)
        let allButRed = HabitColor.allCases.filter { $0 != .red }
        #expect(HabitColor.suggested(avoiding: allButRed) == .red)
    }

    @Test("Default color is the least used when every color is taken")
    func defaultColorLeastUsed() {
        let all = HabitColor.allCases
        // Her renk bir kez, maviden başka hepsi iki kez: en az kullanılan mavi.
        let used = all + all.filter { $0 != .blue }
        #expect(HabitColor.suggested(avoiding: used) == .blue)
        // Eşitlikte öneri sırasında önce gelen.
        #expect(HabitColor.suggested(avoiding: all) == .green)
    }

    @Test("New habit form starts with the suggested color, edit keeps the habit's color")
    func formUsesSuggestedColor() {
        let repository = FakeHabitRepository()
        let create = makeFormViewModel(repository: repository, existingColors: [.green, .orange])
        #expect(create.color == .blue)

        let habit = Habit(name: "Run", icon: "figure.run", color: .red)
        let edit = makeFormViewModel(mode: .edit(habit), repository: repository, existingColors: [.red])
        #expect(edit.color == .red)
    }
}
