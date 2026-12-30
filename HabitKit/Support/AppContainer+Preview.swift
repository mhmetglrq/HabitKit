//
//  AppContainer+Preview.swift
//  HabitKit
//

import Foundation
import SwiftData

#if DEBUG
extension AppContainer {
    /// Örnek verilerle dolu, bellekte çalışan container. Sadece #Preview'lar için.
    static func preview(habits: [Habit] = Habit.previewList) -> AppContainer {
        let container = AppContainer(inMemory: true)
        let context = container.modelContainer.mainContext
        // NEDEN doğrudan context? Preview gövdesi senkron; async repository'yi bekleyemeyiz.
        habits.forEach { context.insert(HabitEntity(from: $0)) }
        try? context.save()
        return container
    }

    /// Sahte servisle öneri ekranı; preview'ların repository'ye dokunmasına gerek kalmasın.
    func previewSuggestionsViewModel(service: HabitSuggestionService? = nil) -> SuggestionsViewModel {
        SuggestionsViewModel(
            service: service ?? FakeHabitSuggestionService(delay: .seconds(1)),
            addHabitUseCase: AddHabitUseCase(repository: habitRepository, entitlements: entitlementService),
            consent: aiConsent
        )
    }
}
#endif
