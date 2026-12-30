//
//  SettingsViewModel.swift
//  HabitKit
//

import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    private(set) var notificationStatus: NotificationAuthorization = .notDetermined
    private(set) var autoBackupStatus: AutoBackup.Status = .unavailable
    /// Onay bekleyen içe aktarma.
    private(set) var pendingImport: BackupImportPlan?
    private(set) var isWorking = false
    /// İşlem sonucu ("Imported" gibi); alert olarak gösterilir.
    var message: String?
    var errorMessage: String?

    @ObservationIgnored private let store: BackupStore
    @ObservationIgnored private let autoBackup: AutoBackup?
    @ObservationIgnored private let permission: NotificationPermission
    @ObservationIgnored private let onImported: () -> Void
    @ObservationIgnored private let now: () -> Date

    /// AI önerileri açık mı (sunucu adresi var mı); gizlilik metni buna göre.
    let isSuggestionsAvailable: Bool
    @ObservationIgnored private let aiConsent: AIConsentStore?

    init(store: BackupStore, autoBackup: AutoBackup?, permission: NotificationPermission,
         isSuggestionsAvailable: Bool = false, aiConsent: AIConsentStore? = nil,
         onImported: @escaping () -> Void = {}, now: @escaping () -> Date = { .now }) {
        self.isSuggestionsAvailable = isSuggestionsAvailable
        self.aiConsent = aiConsent
        self.store = store
        self.autoBackup = autoBackup
        self.permission = permission
        self.onImported = onImported
        self.now = now
    }

    /// Ayarlar'daki "AI suggestions" anahtarı. Kapatınca sunucuya hiçbir istek gitmez.
    var isAIAllowed: Bool {
        get {
            access(keyPath: \.isAIAllowed)
            return aiConsent?.isAllowed ?? false
        }
        set {
            withMutation(keyPath: \.isAIAllowed) { aiConsent?.isAllowed = newValue }
        }
    }

    /// Gizlilik bölümü. AI kapalıysa AI cümlesi yok.
    // NEDEN burada? PrivacyInfo.xcprivacy'deki beyanla (hedef metni, alışkanlık adları ve
    // sayıları, rastgele kimlik) ve izin ekranıyla aynı şeyi söylemeli.
    var privacyText: String {
        let base = "Your habits are stored on this device and in your own iCloud Drive backups. There's no account and no tracking."
        guard isSuggestionsAvailable else { return base }
        return base + " " + Self.aiDisclosure
    }

    /// İzin ekranındaki metnin aynısı; notlar ve başka veri gitmez.
    static let aiDisclosure = "If you allow AI suggestions, your goal, your habit names and how often you did them are sent to our server and to OpenAI to create suggestions. A random ID is used for the daily limit. Notes are never sent."

    var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    func refresh() async {
        notificationStatus = await permission.status()
        autoBackupStatus = await autoBackup?.status() ?? .unavailable
    }

    // MARK: - Dışa aktarma

    func exportFile() async -> BackupFile? {
        do {
            return BackupFile(data: try await store.snapshot(now: now()).encoded())
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    var exportFileName: String {
        "\(AutoBackup.filePrefix)\(CalendarDay(now()).string)"
    }

    // MARK: - İçe aktarma

    /// Dosyayı okur ve özeti gösterir; henüz hiçbir şey yazılmaz.
    func prepareImport(data: Data) async {
        do {
            let document = try BackupDocument.decode(data)
            pendingImport = try await store.plan(for: document)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func prepareImport(from url: URL) async {
        // Dosyalar uygulamasından gelen adres güvenlik kapsamlı.
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            await prepareImport(data: try Data(contentsOf: url))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func confirmImport() async {
        guard let plan = pendingImport, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        pendingImport = nil
        guard !plan.isEmpty else { return }
        do {
            try await store.apply(plan)
            onImported()
            message = "Backup imported."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancelImport() {
        pendingImport = nil
    }
}
