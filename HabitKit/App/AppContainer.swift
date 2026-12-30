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
    let proStore: StoreKitProStore
    let suggestionService: HabitSuggestionService?
    let aiConsent: AIConsent
    let viewModelFactory: ViewModelFactory
    let reminderSync: SyncRemindersUseCase
    let deepLinks = DeepLinkInbox()
    let autoBackup: AutoBackup
    private let isInMemory: Bool

    init(inMemory: Bool = false, locations: StoreLocations = .live) {
        isInMemory = inMemory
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

        let now = Self.makeClock(inMemory: inMemory)
        #if DEBUG
        Self.insertSampleDataIfRequested(into: modelContainer, inMemory: inMemory, today: now())
        #endif

        let base = SwiftDataHabitRepository(container: modelContainer)
        let kilimArchive = KilimArchive(repository: SwiftDataKilimRepository(container: modelContainer))
        // Bellek içi store'da (testler, preview'lar) gerçek bildirim kurulmaz; izin de sabit.
        let notifications = inMemory ? nil : UserNotificationScheduler()
        let sync = SyncRemindersUseCase(repository: base, scheduler: notifications ?? DisabledReminderScheduler())
        reminderSync = sync
        habitRepository = WritesObservingHabitRepository(
            base: base,
            // Bellek içi store'da widget'ların gösterecek verisi yok.
            onWrite: inMemory ? {} : {
                WidgetCenter.shared.reloadAllTimelines()
                Task { await sync.sync() }
            },
            // Biten bir haftanın günü elle değişirse sadece o satır yenilenir.
            onToggle: { date in
                guard let habits = try? await base.fetchHabits() else { return }
                try? await kilimArchive.dayEdited(date, habits: habits, now: now())
            }
        )
        // Bellek içi store'da (testler) son bilinen Pro durumu okunmaz ve yazılmaz.
        let pro = StoreKitProStore(defaults: inMemory ? nil : .standard)
        proStore = pro
        entitlementService = pro
        let proEnabled = Self.isProEnabled
        // Pro kapalıyken ürünler yüklenmez, işlem dinlenmez.
        if !inMemory && proEnabled { pro.start() }
        let consent = Self.makeAIConsent(inMemory: inMemory)
        aiConsent = consent
        // İzin kontrolü servisin önünde: izin yoksa sunucuya hiçbir şey gitmez.
        suggestionService = Self.makeSuggestionService().map { ConsentGatedSuggestionService(base: $0, consent: consent) }
        let backupStore = SwiftDataBackupStore(container: modelContainer)
        // Bellek içi store'da (testler) iCloud'a yazılmaz.
        let folder: @Sendable () -> URL?
        if inMemory {
            folder = { nil }
        } else {
            folder = { AutoBackup.iCloudFolder() }
        }
        let backup = AutoBackup(store: backupStore, folder: folder, now: now)
        autoBackup = backup
        let settings = SettingsDependencies(
            store: backupStore,
            autoBackup: backup,
            // İçe aktarma repository'den geçmiyor: widget'lar ve hatırlatıcılar burada güncellenir.
            onImported: inMemory ? {} : {
                WidgetCenter.shared.reloadAllTimelines()
                Task { await sync.sync() }
            }
        )
        viewModelFactory = ViewModelFactory(
            repository: habitRepository,
            entitlements: entitlementService,
            suggestionService: suggestionService,
            aiConsent: consent,
            notificationPermission: notifications ?? Self.makeFixedPermission(),
            kilimArchive: kilimArchive,
            settings: settings,
            onboarding: Self.makeOnboardingStore(inMemory: inMemory),
            proEnabled: proEnabled,
            now: now
        )
    }

    /// `AppConfig.isProEnabled`. DEBUG'da "-ui-testing-pro" paywall UI testleri için açar.
    static var isProEnabled: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-pro") { return true }
        #endif
        return AppConfig.isProEnabled
    }

    /// "Şimdi". DEBUG'da ekran görüntüleri için "-ui-testing-today 2026-12-31" o günün şu anki saati olur.
    // NEDEN sadece bellek içi store'da? Gerçek veride yanlış gün işaretlenmesin.
    private static func makeClock(inMemory: Bool) -> () -> Date {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if inMemory, let index = arguments.firstIndex(of: "-ui-testing-today"), arguments.indices.contains(index + 1),
           let day = CalendarDay(string: arguments[index + 1]) {
            let offset = Date.now.timeIntervalSince(Calendar.current.startOfDay(for: .now))
            let start = day.date()
            return { start.addingTimeInterval(offset) }
        }
        #endif
        return { .now }
    }

    /// Açılış ve öne geliş: hatırlatıcı penceresi ileri kayar, yapılmış günlerin bildirimi kalkar.
    func appBecameActive() async {
        guard !isInMemory else { return }
        await reminderSync.sync()
        BackgroundRefresh.schedule()
        await autoBackup.runIfNeeded()
    }

    func backgroundRefresh() async {
        guard !isInMemory else { return }
        await reminderSync.sync()
        BackgroundRefresh.schedule()
        await autoBackup.runIfNeeded()
    }

    /// Bildirimdeki "Mark done". Yazma decorator'dan geçtiği için widget'lar ve hatırlatıcılar güncellenir.
    func markDoneFromNotification(habitID: UUID, day: CalendarDay?) async {
        let date = day?.date() ?? .now
        do {
            let marked = try await MarkHabitDoneUseCase(repository: habitRepository).markDone(id: habitID, on: date)
            // Zaten yapılmışsa yazma olmadı; yine de o günün bildirimi temizlensin.
            if !marked { await reminderSync.sync() }
        } catch {
            await reminderSync.sync()
        }
    }

    // NEDEN bellek içinde kapalı? UI testleri ve preview'lar boş store'la açılıyor; ilk açılış
    // ekranı onları örtmesin. "-ui-testing-onboarding" ile gösterilir.
    private static func makeOnboardingStore(inMemory: Bool) -> OnboardingStore {
        guard inMemory else { return UserDefaultsOnboardingStore() }
        let show = ProcessInfo.processInfo.arguments.contains("-ui-testing-onboarding")
        return InMemoryOnboardingStore(isCompleted: !show)
    }

    // NEDEN bellek içinde açık? UI testleri ve preview'lar sahte servisle çalışıyor; izin ekranı
    // "-ui-testing-ask-ai-consent" ile gösterilir.
    private static func makeAIConsent(inMemory: Bool) -> AIConsent {
        guard inMemory else { return AIConsent(defaults: .standard) }
        let ask = ProcessInfo.processInfo.arguments.contains("-ui-testing-ask-ai-consent")
        return AIConsent(defaults: nil, initial: !ask)
    }

    private static func makeFixedPermission() -> NotificationPermission {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-ui-testing-notifications"), arguments.indices.contains(index + 1) {
            switch arguments[index + 1] {
            case "denied": return FixedNotificationPermission(status: .denied, grantsOnRequest: false)
            case "refuses": return FixedNotificationPermission(status: .notDetermined, grantsOnRequest: false)
            default: break
            }
        }
        #endif
        return FixedNotificationPermission(status: .authorized, grantsOnRequest: true)
    }

    #if DEBUG
    // Ekran görüntüleri için: "-ui-testing-sample-data 5" gibi. Ücretsiz limit kontrolü
    // use case'te; burada store'a doğrudan yazıldığı için 5 alışkanlık da eklenebiliyor.
    // NEDEN sadece bellek içi store'da? Kullanıcının gerçek verisine yanlışlıkla yazılmasın.
    private static func insertSampleDataIfRequested(into container: ModelContainer, inMemory: Bool, today: Date) {
        let arguments = ProcessInfo.processInfo.arguments
        guard inMemory,
              let index = arguments.firstIndex(of: SampleData.launchArgument),
              arguments.indices.contains(index + 1) else { return }

        let context = container.mainContext
        for habit in SampleData.habits(variant: arguments[index + 1], today: today) {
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
        case "limit": return FakeHabitSuggestionService(result: .failure(.dailyLimitReached), delay: .milliseconds(300))
        case "support":
            let service = FakeHabitSuggestionService(delay: .milliseconds(300))
            service.supportMessage = FakeHabitSuggestionService.sampleSupportMessage
            return service
        case "quota":
            let service = FakeHabitSuggestionService(delay: .milliseconds(300))
            service.remainingToday = 3
            return service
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
        return AppConfig.suggestionsBaseURL.map { RemoteHabitSuggestionService(baseURL: $0, installID: InstallID.current()) }
    }
}
