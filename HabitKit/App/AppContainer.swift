//
//  AppContainer.swift
//  HabitKit
//
//  Created by Mehmet Güler on 13.11.2026.
//

import Foundation
import SwiftData

@MainActor
final class AppContainer {
    let modelContainer: ModelContainer
    let habitRepository: HabitRepository
    let entitlementService: EntitlementService
    let suggestionService: HabitSuggestionService?
    let viewModelFactory: ViewModelFactory

    init(inMemory: Bool = false){
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)

        do {
            modelContainer = try ModelContainer(
                for: HabitEntity.self,
                configurations: configuration
            )
        } catch {
            fatalError("ModelContainer oluşturulamadı: \(error)")
        }

        habitRepository = SwiftDataHabitRepository(context: modelContainer.mainContext)
        entitlementService = LocalEntitlementService()
        suggestionService = Self.makeSuggestionService()
        viewModelFactory = ViewModelFactory(
            repository: habitRepository,
            entitlements: entitlementService,
            suggestionService: suggestionService
        )
    }

    private static func makeSuggestionService() -> HabitSuggestionService? {
        #if DEBUG
        // UI testleri gerçek bir LLM sunucusuna bağımlı olmasın; ama adres açıkça
        // verildiyse (uçtan uca deneme) gerçek servis kullanılsın.
        let process = ProcessInfo.processInfo
        if process.arguments.contains("-ui-testing"),
           process.environment[AppConfig.baseURLEnvironmentKey] == nil {
            return FakeHabitSuggestionService(delay: .milliseconds(300))
        }
        #endif
        return AppConfig.suggestionsBaseURL.map { RemoteHabitSuggestionService(baseURL: $0) }
    }
}
