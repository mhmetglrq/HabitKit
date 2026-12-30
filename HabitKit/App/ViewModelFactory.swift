//
//  ViewModelFactory.swift
//  HabitKit
//

import Foundation
import Observation

/// Ayarlar ekranının bağımlılıkları.
struct SettingsDependencies {
    let store: BackupStore
    let autoBackup: AutoBackup?
    var onImported: () -> Void = {}
}

// NEDEN ayrı bir factory? View'lar yeni ekranın ViewModel'ini kurmak zorunda ama
// repository'ye erişmemeli. Factory bağımlılıkları private tutar, dışarıya sadece
// hazır ViewModel verir. Environment ile taşındığı için ara view'lar parametre geçirmez.
@MainActor
@Observable
final class ViewModelFactory {
    @ObservationIgnored private let repository: HabitRepository
    @ObservationIgnored private let addHabitUseCase: AddHabitUseCase
    @ObservationIgnored private let suggestionService: HabitSuggestionService?
    @ObservationIgnored private let aiConsent: AIConsentStore
    @ObservationIgnored private let notificationPermission: NotificationPermission
    @ObservationIgnored private let kilimArchive: KilimArchive?
    @ObservationIgnored private let settings: SettingsDependencies?
    @ObservationIgnored private let onboarding: OnboardingStore?
    @ObservationIgnored private let now: () -> Date

    init(repository: HabitRepository, entitlements: EntitlementService,
         suggestionService: HabitSuggestionService?, aiConsent: AIConsentStore? = nil,
         notificationPermission: NotificationPermission,
         kilimArchive: KilimArchive? = nil, settings: SettingsDependencies? = nil, onboarding: OnboardingStore? = nil,
         proEnabled: Bool = true, now: @escaping () -> Date = { .now }) {
        self.repository = repository
        self.onboarding = onboarding
        self.settings = settings
        self.kilimArchive = kilimArchive
        self.now = now
        self.notificationPermission = notificationPermission
        self.addHabitUseCase = AddHabitUseCase(repository: repository, entitlements: entitlements, proEnabled: proEnabled)
        self.suggestionService = suggestionService
        self.aiConsent = aiConsent ?? AIConsent(defaults: nil)
    }

    /// Sunucu adresi yapılandırılmamışsa öneri girişleri hiç gösterilmez.
    var isSuggestionsAvailable: Bool {
        suggestionService != nil
    }

    func makeHabitListViewModel() -> HabitListViewModel {
        HabitListViewModel(repository: repository, addHabitUseCase: addHabitUseCase,
                           kilimArchive: kilimArchive, onboarding: onboarding, now: now)
    }

    func makeFormViewModel(mode: HabitFormViewModel.Mode, existingColors: [HabitColor] = []) -> HabitFormViewModel {
        HabitFormViewModel(mode: mode, repository: repository, addHabitUseCase: addHabitUseCase,
                           permission: notificationPermission, existingColors: existingColors)
    }

    func makeDetailViewModel(habit: Habit) -> HabitDetailViewModel {
        HabitDetailViewModel(habit: habit, repository: repository, permission: notificationPermission)
    }

    func makeOnboardingViewModel() -> OnboardingViewModel {
        OnboardingViewModel(store: onboarding ?? InMemoryOnboardingStore(isCompleted: false), addHabitUseCase: addHabitUseCase)
    }

    func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(store: settings?.store ?? EmptyBackupStore(), autoBackup: settings?.autoBackup,
                          permission: notificationPermission, isSuggestionsAvailable: isSuggestionsAvailable,
                          aiConsent: aiConsent,
                          onImported: settings?.onImported ?? {}, now: now)
    }

    func makeSuggestionsViewModel() -> SuggestionsViewModel? {
        let repository = repository
        return suggestionService.map {
            SuggestionsViewModel(service: $0, addHabitUseCase: addHabitUseCase, consent: aiConsent,
                                 loadHabits: { try await repository.fetchHabits() }, now: now)
        }
    }
}

/// Preview'lar için: boş yedek, içe aktarma bir şey yazmaz.
@MainActor
private struct EmptyBackupStore: BackupStore {
    func snapshot(now: Date) async throws -> BackupDocument { BackupDocument(exportedAt: now, habits: [], kilims: []) }
    func plan(for document: BackupDocument) async throws -> BackupImportPlan {
        BackupImportPlan(document: document, existingHabits: [], existingKilimWeeks: [])
    }
    func apply(_ plan: BackupImportPlan) async throws {}
}
