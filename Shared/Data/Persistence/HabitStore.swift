//
//  HabitStore.swift
//  HabitKit
//

import Foundation
import SwiftData

/// Store dosyalarının nerede olduğu. Testler geçici klasörlerle kendi konumlarını verir.
nonisolated struct StoreLocations: Sendable {
    /// Widget'lardan önceki sürümlerin store'u: uygulama container'ında, SwiftData'nın varsayılan adıyla.
    let legacyStore: URL
    /// App Group'taki yeni store. Grup container'ı alınamazsa (entitlement yoksa) nil.
    let groupStore: URL?
    /// Kopyalama başarıyla kaydedildikten sonra yazılan işaret dosyası.
    let migrationMarker: URL?

    static var live: StoreLocations {
        let group = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: HabitStore.appGroupIdentifier)
        return StoreLocations(
            legacyStore: URL.applicationSupportDirectory.appending(path: "default.store"),
            groupStore: group?.appending(path: "Library/Application Support/HabitKit.store"),
            migrationMarker: group?.appending(path: "Library/Application Support/migration-complete")
        )
    }
}

enum HabitStore {
    static let appGroupIdentifier = "group.com.nevereverstudio.HabitKit"
    static let schema = Schema(versionedSchema: HabitSchemaV3.self)

    enum Role {
        /// Uygulama: gerekiyorsa migration'ı çalıştırır.
        case app
        /// Widget: asla migration yapmaz, sadece grup store'unu okur/yazar.
        case widget
    }

    /// Kullanılacak store'un adresi. Grup store'u yoksa widget için nil (boş durum gösterilir).
    static func storeURL(
        for role: Role,
        locations: StoreLocations = .live,
        migrator: StoreMigrator = StoreMigrator()
    ) -> URL? {
        switch role {
        case .app:
            return migrator.migrateIfNeeded(locations)
        case .widget:
            // NEDEN migration yok? Widget uygulamadan önce açılabilir; iki süreç aynı anda
            // kopyalamaya kalkmasın. Widget o sırada boş bir store görür, uygulama açılınca dolar.
            return locations.groupStore
        }
    }

    /// Belirli bir dosyadaki store. NEDEN açık URL? Varsayılan yapılandırma App Group
    /// entitlement'ı görünce store'u sessizce grup container'ına taşıyordu.
    /// Uygulama, widget ve eski store'un geçici kopyası hep buradan açılır: aynı şema geçiş planı,
    /// ardından yarım kalmış gün dönüşümlerinin tamamlanması.
    static func makeContainer(at url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let configuration = ModelConfiguration(
            schema: schema,
            url: url,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, migrationPlan: HabitMigrationPlan.self, configurations: configuration)
        // NEDEN her açılışta? Geçiş aşaması yarıda kesildiyse (uygulama kapandı, widget süreci
        // öldürüldü) işaretlenmemiş kayıtlar burada tamamlanır. İşaretli kayda dokunulmaz.
        try DayBackfill.run(in: ModelContext(container))
        return container
    }

    static func makeInMemoryContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
