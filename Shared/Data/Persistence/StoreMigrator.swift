//
//  StoreMigrator.swift
//  HabitKit
//

import Foundation
import OSLog
import SwiftData

/// Eski store'daki alışkanlıkları bir kez App Group store'una kopyalar.
///
/// Kurallar:
/// - Hangi store'un kullanılacağına sadece işaret dosyası karar verir. Grup store'unun var olup
///   olmaması önemsiz; widget uygulamadan önce boş bir store oluşturmuş olabilir.
/// - İşaret, kopya başarıyla kaydedildikten sonra yazılır. Ondan önceki her hata eski store'la
///   devam etmek demektir; sonraki açılışta yeniden denenir.
/// - Eski dosyalara hiç dokunulmaz (taşınmaz, silinmez, yeniden adlandırılmaz); yedek olarak kalır.
struct StoreMigrator {
    typealias CopyRecords = (_ legacy: URL, _ group: URL) throws -> Void

    var copyRecords: CopyRecords = StoreMigrator.copyRecords(from:to:)
    var fileManager: FileManager = .default

    private static let logger = Logger(subsystem: "com.nevereverstudio.HabitKit", category: "StoreMigrator")

    /// Bu açılışta kullanılacak store'un adresi.
    func migrateIfNeeded(_ locations: StoreLocations) -> URL {
        guard let group = locations.groupStore, let marker = locations.migrationMarker else {
            // Grup container'ı yok (entitlement eksik): çökmek yerine eski yerde devam.
            Self.logger.error("App Group container is unavailable; using the legacy store")
            return locations.legacyStore
        }

        if fileManager.fileExists(atPath: marker.path) {
            return group
        }

        do {
            if fileManager.fileExists(atPath: locations.legacyStore.path) {
                try copyRecords(locations.legacyStore, group)
            }
            try writeMarker(at: marker)
            return group
        } catch {
            // NEDEN eski store? Boş bir grup store'u göstermek kullanıcıya verisi silinmiş gibi
            // görünürdü. İşaret yazılmadığı için bir sonraki açılış yeniden dener.
            Self.logger.error("Store migration failed, keeping the legacy store: \(error.localizedDescription, privacy: .public)")
            return locations.legacyStore
        }
    }

    private func writeMarker(at url: URL) throws {
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("1".utf8).write(to: url, options: .atomic)
    }

    // NEDEN dosya değil kayıt kopyası? Veri WAL dosyasında yarım duruyor olabilir; dosyaları
    // kopyalamak tutarsız bir veritabanı üretebilirdi. SwiftData üzerinden okumak hep tutarlı.
    static func copyRecords(from legacyURL: URL, to groupURL: URL) throws {
        // Kapsam sınırlı: container'lar fonksiyondan çıkınca bırakılır.
        let legacy = try HabitStore.makeContainer(at: legacyURL, readOnly: true)
        let group = try HabitStore.makeContainer(at: groupURL)
        let source = ModelContext(legacy)
        let target = ModelContext(group)

        // Yarıda kalmış bir önceki deneme bazı kayıtları kopyalamış olabilir; tekrar eklenmesin.
        let existingIDs = Set(try target.fetch(FetchDescriptor<HabitEntity>()).map(\.id))

        for entity in try source.fetch(FetchDescriptor<HabitEntity>()) where !existingIDs.contains(entity.id) {
            // Alanlar ham haliyle kopyalanıyor; domain'e çevirmek tanınmayan bir rengi maviye çevirirdi.
            target.insert(HabitEntity(
                id: entity.id,
                name: entity.name,
                details: entity.details,
                icon: entity.icon,
                colorRaw: entity.colorRaw,
                createdAt: entity.createdAt,
                completions: entity.completionDates
            ))
        }
        try target.save()
    }
}
