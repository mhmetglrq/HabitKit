//
//  AppContainer.swift
//  HabitKit
//
//  Created by Mehmet Güler on 13.11.2026.
//

import Foundation
import SwiftData
import WidgetKit

@MainActor
final class AppContainer {
    let modelContainer: ModelContainer
    let habitRepository: HabitRepository
    let entitlementService: EntitlementService
    let suggestionService: HabitSuggestionService?
    let viewModelFactory: ViewModelFactory

    init(inMemory: Bool = false, locations: StoreLocations = .live) {
        do {
            if inMemory {
                modelContainer = try HabitStore.makeInMemoryContainer()
            } else {
                // Migration burada, container kurulmadan önce çalışır; hangi store'un açılacağını o seçer.
                // Grup container'ı varken .app rolü her zaman bir adres döndürür.
                let url = HabitStore.storeURL(for: .app, locations: locations) ?? locations.legacyStore
                modelContainer = try HabitStore.makeContainer(at: url)
            }
        } catch {
            fatalError("ModelContainer oluşturulamadı: \(error)")
        }

        if !inMemory {
            // NEDEN açılışta? Migration az önce veriyi grup store'una taşımış olabilir; ondan önce
            // eklenmiş widget'lar boş store'u görmüştü. Yeni sürüm kurulunca da güncel çizilsinler.
            WidgetCenter.shared.reloadAllTimelines()
        }

        #if DEBUG
        Self.insertSampleDataIfRequested(into: modelContainer, inMemory: inMemory)
        #endif

        habitRepository = WidgetReloadingHabitRepository(
            base: SwiftDataHabitRepository(container: modelContainer),
            // Bellek içi store'da (testler, preview'lar) widget'ların gösterecek verisi yok.
            reload: inMemory ? {} : { WidgetCenter.shared.reloadAllTimelines() }
        )
        entitlementService = LocalEntitlementService()
        suggestionService = Self.makeSuggestionService()
        viewModelFactory = ViewModelFactory(
            repository: habitRepository,
            entitlements: entitlementService,
            suggestionService: suggestionService
        )
    }

    #if DEBUG
    // Ekran görüntüleri için: "-ui-testing-sample-data 5" gibi. Ücretsiz limit kontrolü
    // use case'te; burada store'a doğrudan yazıldığı için 5 alışkanlık da eklenebiliyor.
    // NEDEN sadece bellek içi store'da? Kullanıcının gerçek verisine yanlışlıkla yazılmasın.
    private static func insertSampleDataIfRequested(into container: ModelContainer, inMemory: Bool) {
        let arguments = ProcessInfo.processInfo.arguments
        guard inMemory,
              let index = arguments.firstIndex(of: SampleData.launchArgument),
              arguments.indices.contains(index + 1) else { return }

        let context = container.mainContext
        for habit in SampleData.habits(variant: arguments[index + 1]) {
            context.insert(HabitEntity(from: habit))
        }
        try? context.save()
    }
    #endif

    #if DEBUG
    // Ekran görüntüleri için öneri durumları: "-ui-testing-suggestions empty" gibi.
    private static func makeFakeSuggestionService(arguments: [String]) -> FakeHabitSuggestionService {
        let mode = arguments.firstIndex(of: "-ui-testing-suggestions")
            .flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        switch mode {
        case "slow": return FakeHabitSuggestionService(delay: .seconds(120))
        case "empty": return FakeHabitSuggestionService(result: .success([]), delay: .milliseconds(300))
        case "failed": return FakeHabitSuggestionService(result: .failure(.serviceUnavailable), delay: .milliseconds(300))
        default: return FakeHabitSuggestionService(delay: .milliseconds(300))
        }
    }
    #endif

    private static func makeSuggestionService() -> HabitSuggestionService? {
        #if DEBUG
        // UI testleri gerçek bir LLM sunucusuna bağımlı olmasın; ama adres açıkça
        // verildiyse (uçtan uca deneme) gerçek servis kullanılsın.
        let process = ProcessInfo.processInfo
        if process.arguments.contains("-ui-testing"),
           process.environment[AppConfig.baseURLEnvironmentKey] == nil {
            return makeFakeSuggestionService(arguments: process.arguments)
        }
        #endif
        return AppConfig.suggestionsBaseURL.map { RemoteHabitSuggestionService(baseURL: $0) }
    }
}
