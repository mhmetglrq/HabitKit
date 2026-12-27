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
        viewModelFactory = ViewModelFactory(
            repository: habitRepository,
            entitlements: entitlementService
        )
    }
}
