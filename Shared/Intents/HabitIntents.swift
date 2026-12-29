//
//  HabitIntents.swift
//  HabitKit
//

import AppIntents
import Foundation
import SwiftData
import WidgetKit

/// Widget'ların ve intent'lerin store erişimi. Her zaman grup store'u; migration'ı sadece uygulama yapar.
enum WidgetData {
    static func repository() -> SwiftDataHabitRepository? {
        guard let url = HabitStore.storeURL(for: .widget),
              let container = try? HabitStore.makeContainer(at: url) else { return nil }
        return SwiftDataHabitRepository(container: container)
    }

    static func habits() async -> [Habit] {
        (try? await repository()?.fetchHabits()) ?? []
    }
}

struct HabitAppEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Habit")
    static let defaultQuery = HabitEntityQuery()

    let id: UUID
    let name: String
    let icon: String

    init(_ habit: Habit) {
        id = habit.id
        name = habit.name
        icon = habit.icon
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: icon))
    }
}

struct HabitEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [HabitAppEntity] {
        await WidgetData.habits().filter { identifiers.contains($0.id) }.map(HabitAppEntity.init)
    }

    func suggestedEntities() async throws -> [HabitAppEntity] {
        await WidgetData.habits().filter { !$0.isArchived }.map(HabitAppEntity.init)
    }
}

/// Küçük ve dairesel widget'ta hangi alışkanlığın gösterileceği.
struct SelectHabitIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose Habit"
    static let description = IntentDescription("Pick the habit this widget shows.")

    @Parameter(title: "Habit")
    var habit: HabitAppEntity?

    init() {}

    init(habit: HabitAppEntity?) {
        self.habit = habit
    }
}

/// Widget'taki kontrol butonu: uygulamayı açmadan bugünü işaretler ya da geri alır.
struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark Habit for Today"
    // Kısayollar uygulamasında görünmesin; sadece widget butonları için.
    static let isDiscoverable = false

    @Parameter(title: "Habit ID")
    var habitID: String

    init() {}

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    // Repository ve SwiftData context main actor'da yaşıyor.
    @MainActor
    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: habitID), let repository = WidgetData.repository() else {
            return .result()
        }
        try await repository.toggleCompletion(id: id, on: .now)
        // Aynı alışkanlığı gösteren diğer widget'lar da güncellensin.
        WidgetCenter.shared.reloadAllTimelines()
        // İşaretlenen günün hatırlatıcısı kalksın, geri alınınca yeniden kurulsun. Uzantı
        // bildirimlere erişemezse uygulama bir sonraki açılışta aynı eşitlemeyi yapar.
        await SyncRemindersUseCase(repository: repository, scheduler: UserNotificationScheduler()).sync()
        return .result()
    }
}
