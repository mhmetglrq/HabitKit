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
    static let schema = Schema([HabitEntity.self])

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
    static func makeContainer(at url: URL, readOnly: Bool = false) throws -> ModelContainer {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let configuration = ModelConfiguration(
            schema: schema,
            url: url,
            allowsSave: !readOnly,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: configuration)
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
