//
//  HabitSchema.swift
//  HabitKit
//

import Foundation
import OSLog
import SwiftData

/// İlk yayınlanan şema: günler yerel gece yarısının Date'i olarak.
// NEDEN birebir kopya? SwiftData eski store'u bu tanımın özetiyle tanıyor; tek bir alan
// farkı eski kullanıcıların store'unun açılamaması demek. Bu dosyadaki V1'e dokunulmaz.
enum HabitSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [HabitEntity.self] }

    @Model
    final class HabitEntity {
        var id: UUID = UUID()
        var name: String = ""
        var details: String = ""
        var icon: String = "star.fill"
        var colorRaw: String = "blue"
        var createdAt: Date = Date.now
        var completionDates: [Date] = []

        init(id: UUID, name: String, details: String, icon: String, colorRaw: String, createdAt: Date, completions: [Date]) {
            self.id = id
            self.name = name
            self.details = details
            self.icon = icon
            self.colorRaw = colorRaw
            self.createdAt = createdAt
            self.completionDates = completions
        }
    }
}

/// Saat diliminden bağımsız günler, hatırlatıcı, haftalık hedef ve duraklatma.
// NEDEN hepsi tek sürümde? Her şema geçişi bir risk; C aşamasının bütün alanları bir kerede
// eklenip bir kez taşınıyor. Hatırlatıcı/hedef/duraklatma alanları şimdilik varsayılanda kalıyor.
enum HabitSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [HabitEntity.self] }

    @Model
    final class HabitEntity {
        var id: UUID = UUID()
        var name: String = ""
        var details: String = ""
        var icon: String = "star.fill"
        var colorRaw: String = "blue"
        var createdAt: Date = Date.now
        /// V1'deki günler. Dönüşümden sonra da dokunulmadan yedek olarak kalır; okunmaz.
        var completionDates: [Date] = []
        /// Tamamlanan günler, `yyyy-MM-dd`.
        var completionDays: [String] = []
        /// completionDates bu kayıtta completionDays'e dönüştürüldü mü. Yeni kayıtlar true doğar.
        var daysMigrated: Bool = false
        /// Günün dakikası (ör. 8:30 = 510); -1 kapalı.
        var reminderMinutes: Int = -1
        /// Hatırlatıcı günleri, bit maskesi (bit 0 = pazar).
        var reminderWeekdays: Int = 0
        /// Haftada kaç gün; 7 = her gün.
        var weeklyTarget: Int = 7
        /// Duraklatma başlangıçları ve devam günleri (`yyyy-MM-dd`, açık uçlu için boş).
        var pauseStarts: [String] = []
        var pauseEnds: [String] = []

        init(id: UUID, name: String, details: String, icon: String, colorRaw: String, createdAt: Date, completionDays: [String]) {
            self.id = id
            self.name = name
            self.details = details
            self.icon = icon
            self.colorRaw = colorRaw
            self.createdAt = createdAt
            self.completionDays = completionDays
            self.daysMigrated = true
        }
    }
}

/// Biten haftaların kilimleri. Alışkanlık modeli V2'deki ile aynı sınıf.
// NEDEN alışkanlık aynı sınıf? Bu sürümde alışkanlıkta hiçbir alan değişmiyor; aynı tanımı
// kullanmak, geçişin sadece yeni bir tablo eklemesi (lightweight) demek.
enum HabitSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { [HabitSchemaV2.HabitEntity.self, KilimWeekEntity.self] }

    /// Biten bir haftanın kilimi; hafta bittikten sonra alışkanlık silinse ya da hedef değişse
    /// de değişmesin diye saklanıyor.
    @Model
    final class KilimWeekEntity {
        /// Haftanın ilk günü, `yyyy-MM-dd`.
        var weekStart: String = ""
        var patternID: String = ""
        /// Gün başına dokunan kare (0...9); 0 = haftanın ilk günü.
        var wovenCells: [Int] = []
        var savedAt: Date = Date.now

        init(weekStart: String, patternID: String, wovenCells: [Int], savedAt: Date = .now) {
            self.weekStart = weekStart
            self.patternID = patternID
            self.wovenCells = wovenCells
            self.savedAt = savedAt
        }
    }
}

/// Elle sıralama ve arşiv. Kilim tablosu V3'teki ile aynı sınıf.
// NEDEN yeni alışkanlık sınıfı? İki alan ekleniyor; ikisinin de varsayılanı var, geçiş lightweight.
// Var olan kayıtlar sortOrder 0 ile gelir; liste eşitlikte createdAt'e baktığı için sıra değişmez.
enum HabitSchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }
    static var models: [any PersistentModel.Type] { [HabitEntity.self, HabitSchemaV3.KilimWeekEntity.self] }

    @Model
    final class HabitEntity {
        var id: UUID = UUID()
        var name: String = ""
        var details: String = ""
        var icon: String = "star.fill"
        var colorRaw: String = "blue"
        var createdAt: Date = Date.now
        /// V1'deki günler. Dönüşümden sonra da dokunulmadan yedek olarak kalır; okunmaz.
        var completionDates: [Date] = []
        /// Tamamlanan günler, `yyyy-MM-dd`.
        var completionDays: [String] = []
        /// completionDates bu kayıtta completionDays'e dönüştürüldü mü. Yeni kayıtlar true doğar.
        var daysMigrated: Bool = false
        /// Günün dakikası (ör. 8:30 = 510); -1 kapalı.
        var reminderMinutes: Int = -1
        /// Hatırlatıcı günleri, bit maskesi (bit 0 = pazar).
        var reminderWeekdays: Int = 0
        /// Haftada kaç gün; 7 = her gün.
        var weeklyTarget: Int = 7
        /// Duraklatma başlangıçları ve devam günleri (`yyyy-MM-dd`, açık uçlu için boş).
        var pauseStarts: [String] = []
        var pauseEnds: [String] = []
        /// Listedeki sıra; küçük önce, eşitlikte createdAt.
        var sortOrder: Int = 0
        /// Arşivlendiği gün (`yyyy-MM-dd`); boş = arşivde değil.
        var archivedDay: String = ""

        init(id: UUID, name: String, details: String, icon: String, colorRaw: String, createdAt: Date, completionDays: [String]) {
            self.id = id
            self.name = name
            self.details = details
            self.icon = icon
            self.colorRaw = colorRaw
            self.createdAt = createdAt
            self.completionDays = completionDays
            self.daysMigrated = true
        }
    }
}

enum HabitMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [HabitSchemaV1.self, HabitSchemaV2.self, HabitSchemaV3.self, HabitSchemaV4.self] }
    static var stages: [MigrationStage] { [v1ToV2, v2ToV3, v3ToV4] }

    // Sadece varsayılanlı iki alan ekleniyor; mevcut değerlere dokunulmuyor.
    static let v3ToV4 = MigrationStage.lightweight(fromVersion: HabitSchemaV3.self, toVersion: HabitSchemaV4.self)

    // Sadece yeni tablo ekleniyor; mevcut kayıtlara dokunulmuyor.
    static let v2ToV3 = MigrationStage.lightweight(fromVersion: HabitSchemaV2.self, toVersion: HabitSchemaV3.self)

    // NEDEN custom? Yeni alanlar varsayılanla lightweight eklenir ama günlerin Date'ten metne
    // dönüşümü veri işi. Dönüşüm sadece bu aşamaya bağlı değil: store her açıldığında
    // DayBackfill yarım kalan kayıtları da tamamlıyor (bkz. HabitStore.makeContainer).
    static let v1ToV2 = MigrationStage.custom(
        fromVersion: HabitSchemaV1.self,
        toVersion: HabitSchemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            try DayBackfill.run(in: context, entity: HabitSchemaV2.HabitEntity.self)
        }
    )
}

/// DayBackfill'in okuyup yazdığı alanlar; V2 ve güncel sınıfta aynı.
protocol LegacyDaysRecord: PersistentModel {
    var completionDates: [Date] { get }
    var completionDays: [String] { get set }
    var daysMigrated: Bool { get set }
}

extension HabitSchemaV2.HabitEntity: LegacyDaysRecord {}
extension HabitSchemaV4.HabitEntity: LegacyDaysRecord {}

/// V1 günlerini (completionDates) completionDays'e çeviren, tekrar çalışması zararsız adım.
enum DayBackfill {
    private static let logger = Logger(subsystem: "com.nevereverstudio.HabitKit", category: "DayBackfill")

    /// Dönüştürülen kayıt sayısı.
    @discardableResult
    // NEDEN sınıf parametresi? Geçiş aşamasında context V2 modelini, açılışta güncel modeli tanıyor.
    static func run(in context: ModelContext, timeZone: TimeZone = .current) throws -> Int {
        try run(in: context, entity: HabitEntity.self, timeZone: timeZone)
    }

    @discardableResult
    static func run<Entity: LegacyDaysRecord>(in context: ModelContext, entity: Entity.Type,
                                              timeZone: TimeZone = .current) throws -> Int {
        // Bellekte süzülüyor: genel tipte #Predicate kurulamıyor; kayıt sayısı küçük.
        let pending = try context.fetch(FetchDescriptor<Entity>()).filter { !$0.daysMigrated }
        guard !pending.isEmpty else { return 0 }
        for entity in pending {
            // Günler ve işaret aynı kayıtta, aynı save'de: yarıda kesilirse ikisi birden yazılmamış olur.
            let converted = Set(entity.completionDates.map { CalendarDay.fromLegacyMidnight($0, timeZone: timeZone) })
            let existing = Set(entity.completionDays.compactMap(CalendarDay.init(string:)))
            entity.completionDays = existing.union(converted).sorted().map(\.string)
            entity.daysMigrated = true
        }
        try context.save()
        // Hangi sürecin (uygulama ya da widget) dönüştürdüğü sahadaki sorunlarda lazım.
        logger.notice("Converted days of \(pending.count, privacy: .public) habits in \(ProcessInfo.processInfo.processName, privacy: .public)")
        return pending.count
    }
}
