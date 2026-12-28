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
    @ObservationIgnored private let suggestionService: HabitSuggestionService?
    @ObservationIgnored private let notificationPermission: NotificationPermission

    init(repository: HabitRepository, entitlements: EntitlementService,
         suggestionService: HabitSuggestionService?, notificationPermission: NotificationPermission) {
        self.repository = repository
        self.notificationPermission = notificationPermission
        self.addHabitUseCase = AddHabitUseCase(repository: repository, entitlements: entitlements)
        self.suggestionService = suggestionService
    }

    /// Sunucu adresi yapılandırılmamışsa öneri girişleri hiç gösterilmez.
    var isSuggestionsAvailable: Bool {
        suggestionService != nil
    }

    func makeHabitListViewModel() -> HabitListViewModel {
        HabitListViewModel(repository: repository, addHabitUseCase: addHabitUseCase)
    }

    func makeFormViewModel(mode: HabitFormViewModel.Mode, existingColors: [HabitColor] = []) -> HabitFormViewModel {
        HabitFormViewModel(mode: mode, repository: repository, addHabitUseCase: addHabitUseCase,
                           permission: notificationPermission, existingColors: existingColors)
    }

    func makeDetailViewModel(habit: Habit) -> HabitDetailViewModel {
        HabitDetailViewModel(habit: habit, repository: repository, permission: notificationPermission)
    }

    func makeSuggestionsViewModel() -> SuggestionsViewModel? {
        suggestionService.map { SuggestionsViewModel(service: $0, addHabitUseCase: addHabitUseCase) }
    }
}
