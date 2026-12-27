//
//  ViewModelFactory.swift
//  HabitKit
//

import Foundation
import Observation

// NEDEN ayrı bir factory? View'lar yeni ekranın ViewModel'ini kurmak zorunda ama
// repository'ye erişmemeli. Factory bağımlılıkları private tutar, dışarıya sadece
// hazır ViewModel verir. Environment ile taşındığı için ara view'lar parametre geçirmez.
@MainActor
@Observable
final class ViewModelFactory {
    @ObservationIgnored private let repository: HabitRepository
    @ObservationIgnored private let addHabitUseCase: AddHabitUseCase

    init(repository: HabitRepository, entitlements: EntitlementService) {
        self.repository = repository
        self.addHabitUseCase = AddHabitUseCase(repository: repository, entitlements: entitlements)
    }

    func makeHabitListViewModel() -> HabitListViewModel {
        HabitListViewModel(repository: repository, addHabitUseCase: addHabitUseCase)
    }

    func makeFormViewModel(mode: HabitFormViewModel.Mode) -> HabitFormViewModel {
        HabitFormViewModel(mode: mode, repository: repository, addHabitUseCase: addHabitUseCase)
    }

    func makeDetailViewModel(habit: Habit) -> HabitDetailViewModel {
        HabitDetailViewModel(habit: habit, repository: repository)
    }
}
