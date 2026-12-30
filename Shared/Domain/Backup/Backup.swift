//
//  Backup.swift
//  HabitKit
//

import Foundation

/// JSON yedeğin biçimi: alışkanlıklar (günleriyle), saklanan kilimler.
// NEDEN domain'den ayrı DTO'lar? Yedek dosyası sürümler arasında taşınıyor; modeldeki bir ad
// değişikliği eski yedeklerin okunamaması demek olmasın.
nonisolated struct BackupDocument: Codable, Equatable, Sendable {
    static let currentVersion = 1
    static let formatName = "kilim-habits-backup"

    var format = BackupDocument.formatName
    var version = BackupDocument.currentVersion
    var exportedAt: Date
    var habits: [HabitRecord]
    var kilims: [KilimRecord]

    struct HabitRecord: Codable, Equatable, Sendable {
        var id: UUID
        var name: String
        var details: String
        var icon: String
        var color: String
        var createdAt: Date
        /// `yyyy-MM-dd`, eskiden yeniye.
        var completedDays: [String]
        var reminderMinutes: Int?
        var reminderWeekdays: Int?
        var weeklyTarget: Int
        var pauses: [PauseRecord]
        var archivedOn: String?
    }

    struct PauseRecord: Codable, Equatable, Sendable {
        var start: String
        var end: String?
    }

    struct KilimRecord: Codable, Equatable, Sendable {
        var weekStart: String
        var patternID: String
        var rows: [Int]
    }

    init(exportedAt: Date, habits: [Habit], kilims: [KilimWeek]) {
        self.exportedAt = exportedAt
        self.habits = habits.map { habit in
            HabitRecord(
                id: habit.id, name: habit.name, details: habit.details, icon: habit.icon,
                color: habit.color.rawValue, createdAt: habit.createdAt,
                completedDays: habit.completedDays.sorted().map(\.string),
                reminderMinutes: habit.reminder?.minutesOfDay, reminderWeekdays: habit.reminder?.weekdayMask,
                weeklyTarget: habit.goal.weeklyTarget,
                pauses: habit.pauses.map { PauseRecord(start: $0.start.string, end: $0.end?.string) },
                archivedOn: habit.archivedOn?.string
            )
        }
        self.kilims = kilims.sorted { $0.weekStart < $1.weekStart }.map {
            KilimRecord(weekStart: $0.weekStart.string, patternID: $0.patternID, rows: $0.rows)
        }
    }

    // MARK: - Kodlama

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    func encoded() throws -> Data {
        try Self.encoder().encode(self)
    }

    static func decode(_ data: Data) throws -> BackupDocument {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let document = try? decoder.decode(BackupDocument.self, from: data),
              document.format == formatName else { throw BackupError.notABackup }
        guard document.version <= currentVersion else { throw BackupError.newerVersion }
        return document
    }

    // MARK: - Domain

    /// Okunabilen alışkanlıklar; tanınmayan renk maviye döner (uygulamadaki eşlemeyle aynı).
    var domainHabits: [Habit] {
        habits.map { record in
            Habit(
                id: record.id, name: record.name, details: record.details, icon: record.icon,
                color: HabitColor(rawValue: record.color) ?? .blue, createdAt: record.createdAt,
                completedDays: Set(record.completedDays.compactMap(CalendarDay.init(string:))),
                reminder: Reminder(minutesOfDay: record.reminderMinutes ?? -1, weekdayMask: record.reminderWeekdays ?? 0),
                goal: HabitGoal(weeklyTarget: record.weeklyTarget),
                pauses: record.pauses.compactMap { pause in
                    CalendarDay(string: pause.start).map { PausePeriod(start: $0, end: pause.end.flatMap(CalendarDay.init(string:))) }
                }.sorted { $0.start < $1.start },
                archivedOn: record.archivedOn.flatMap(CalendarDay.init(string:))
            )
        }
    }

    var domainKilims: [KilimWeek] {
        kilims.compactMap { record in
            guard let start = CalendarDay(string: record.weekStart), record.rows.count == KilimPattern.rows else { return nil }
            return KilimWeek(weekStart: start, patternID: record.patternID,
                             rows: record.rows.map { min(max($0, 0), KilimPattern.columns) })
        }
    }
}

nonisolated enum BackupError: LocalizedError, Equatable {
    case notABackup
    case newerVersion

    var errorDescription: String? {
        switch self {
        case .notABackup: "This file isn't a Kilim backup."
        case .newerVersion: "This backup was made by a newer version of Kilim. Update the app and try again."
        }
    }
}

/// İçe aktarmanın ne yapacağı. Hiçbir şey silinmez ve değiştirilmez; sadece eklenir.
// NEDEN birleştirme? İçe aktarma mevcut veriyi sessizce silmemeli. Aynı id'li alışkanlıkta
// sadece eksik günler eklenir; isim, renk, hedef gibi alanlar cihazdaki gibi kalır.
// Aynı haftanın kilimi varsa cihazdaki kalır.
nonisolated struct BackupImportPlan: Equatable, Sendable {
    /// Cihazda olmayan alışkanlıklar, yedekteki haliyle eklenir.
    var newHabits: [Habit]
    /// Cihazdaki alışkanlıklara eklenecek günler (sadece eksik olanlar).
    var addedDays: [UUID: Set<CalendarDay>]
    /// Cihazda olmayan haftaların kilimleri.
    var newKilims: [KilimWeek]

    init(document: BackupDocument, existingHabits: [Habit], existingKilimWeeks: [CalendarDay]) {
        let existing = Dictionary(existingHabits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var newHabits: [Habit] = []
        var addedDays: [UUID: Set<CalendarDay>] = [:]
        for habit in document.domainHabits {
            if let current = existing[habit.id] {
                let missing = habit.completedDays.subtracting(current.completedDays)
                if !missing.isEmpty { addedDays[habit.id, default: []].formUnion(missing) }
            } else if !newHabits.contains(where: { $0.id == habit.id }) {
                newHabits.append(habit)
            }
        }
        let stored = Set(existingKilimWeeks)
        var seen = Set<CalendarDay>()
        self.newKilims = document.domainKilims.filter { !stored.contains($0.weekStart) && seen.insert($0.weekStart).inserted }
        self.newHabits = newHabits
        self.addedDays = addedDays
    }

    var updatedHabitCount: Int { addedDays.count }
    var addedDayCount: Int { addedDays.values.reduce(0) { $0 + $1.count } }
    var isEmpty: Bool { newHabits.isEmpty && addedDays.isEmpty && newKilims.isEmpty }

    /// Onaydan önce gösterilen özet.
    var summary: String {
        guard !isEmpty else { return "Everything in this backup is already on this device. Nothing will change." }
        var lines: [String] = []
        if !newHabits.isEmpty {
            lines.append(newHabits.count == 1 ? "1 new habit" : "\(newHabits.count) new habits")
        }
        if !addedDays.isEmpty {
            let days = addedDayCount == 1 ? "1 day" : "\(addedDayCount) days"
            let habits = updatedHabitCount == 1 ? "1 habit you have" : "\(updatedHabitCount) habits you have"
            lines.append("\(days) added to \(habits)")
        }
        if !newKilims.isEmpty {
            lines.append(newKilims.count == 1 ? "1 past kilim" : "\(newKilims.count) past kilims")
        }
        return lines.joined(separator: "\n") + "\n\nNothing on this device is removed or changed."
    }
}

/// Yedeğin okunduğu ve uygulandığı yer.
@MainActor
protocol BackupStore {
    func snapshot(now: Date) async throws -> BackupDocument
    /// Kilim haftaları dahil mevcut veriyle plan.
    func plan(for document: BackupDocument) async throws -> BackupImportPlan
    /// Planı tek seferde yazar: ya hepsi ya hiçbiri.
    func apply(_ plan: BackupImportPlan) async throws
}
