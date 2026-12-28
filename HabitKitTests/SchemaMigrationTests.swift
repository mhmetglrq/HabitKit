//
//  SchemaMigrationTests.swift
//  HabitKitTests
//

import CryptoKit
import Foundation
import SwiftData
import Testing
@testable import HabitKit

private final class FixtureToken {}

// V1 (Date günleri) → V2 (saat diliminden bağımsız günler) geçişi, gerçek SQLite ile.
@MainActor
@Suite("Schema Migration", .serialized)
final class SchemaMigrationTests {
    let root: URL
    let locations: StoreLocations

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "SchemaMigrationTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        locations = StoreLocations(
            legacyStore: root.appending(path: "App/Library/Application Support/default.store"),
            groupStore: root.appending(path: "Group/Library/Application Support/HabitKit.store"),
            migrationMarker: root.appending(path: "Group/Library/Application Support/migration-complete")
        )
    }

    // MARK: - Yardımcılar

    struct V1Habit {
        var id = UUID()
        let name: String
        let dates: [Date]
    }

    /// Eski biçimdeki günler: cihazın yerel gece yarısı.
    private func midnights(_ offsets: [Int]) -> [Date] {
        let today = Calendar.current.startOfDay(for: .now)
        return offsets.map { Calendar.current.date(byAdding: .day, value: -$0, to: today)! }
    }

    private func writeV1(_ habits: [V1Habit], to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: HabitSchemaV1.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = ModelContext(container)
        for habit in habits {
            context.insert(HabitSchemaV1.HabitEntity(id: habit.id, name: habit.name, details: "", icon: "star", colorRaw: "green", createdAt: habit.dates.min() ?? .now, completions: habit.dates))
        }
        try context.save()
    }

    /// V1 store'u V1 şemasıyla okur (geçişten önceki gerçek değerler).
    private func readV1(_ url: URL) throws -> [UUID: (name: String, dates: [Date])] {
        let schema = Schema(versionedSchema: HabitSchemaV1.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let entities = try ModelContext(container).fetch(FetchDescriptor<HabitSchemaV1.HabitEntity>())
        return Dictionary(uniqueKeysWithValues: entities.map { ($0.id, ($0.name, $0.completionDates)) })
    }

    private func entities(_ url: URL) throws -> [HabitEntity] {
        try ModelContext(HabitStore.makeContainer(at: url)).fetch(FetchDescriptor<HabitEntity>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func habits(_ url: URL) async throws -> [Habit] {
        try await SwiftDataHabitRepository(container: HabitStore.makeContainer(at: url)).fetchHabits()
    }

    private func expectedDays(_ dates: [Date]) -> Set<CalendarDay> {
        Set(dates.map { CalendarDay.fromLegacyMidnight($0) })
    }

    private func fixture(_ name: String, to url: URL) throws {
        let source = try #require(Bundle(for: FixtureToken.self).url(forResource: name, withExtension: "sqlite"))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source, to: url)
    }

    private func hashes(of url: URL) throws -> [String: String] {
        var result: [String: String] = [:]
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(filePath: url.path + suffix)
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            result[suffix] = SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
        }
        return result
    }

    // MARK: - Testler

    @Test("V1 days are kept exactly and the old dates stay as a backup")
    func v1DaysKept() async throws {
        let running = V1Habit(name: "Running", dates: midnights([0, 1, 2, 5]))
        let reading = V1Habit(name: "Reading", dates: midnights([3]))
        let empty = V1Habit(name: "Empty", dates: [])
        let url = locations.groupStore!
        try writeV1([running, reading, empty], to: url)

        let migrated = try entities(url)

        #expect(migrated.count == 3)
        for (original, entity) in zip([running, reading, empty], migrated.sorted { a, b in
            [running.id, reading.id, empty.id].firstIndex(of: a.id)! < [running.id, reading.id, empty.id].firstIndex(of: b.id)!
        }) {
            #expect(entity.id == original.id)
            #expect(entity.daysMigrated)
            #expect(Set(entity.completionDays.compactMap(CalendarDay.init(string:))) == expectedDays(original.dates))
            #expect(Set(entity.completionDates) == Set(original.dates), "backup untouched")
            #expect(entity.reminderMinutes == -1)
            #expect(entity.weeklyTarget == 7)
            #expect(entity.pauseStarts.isEmpty)
        }
        let domain = try await habits(url)
        #expect(domain.first { $0.id == running.id }?.currentStreak() == 3)
    }

    @Test("Real stores from the previous release migrate with every habit and day", arguments: ["v1-group", "v1-legacy"])
    func realPreviousReleaseStore(fixtureName: String) async throws {
        let url = root.appending(path: "\(fixtureName)/HabitKit.store")
        let v1Copy = root.appending(path: "\(fixtureName)-v1/HabitKit.store")
        try fixture(fixtureName, to: url)
        try fixture(fixtureName, to: v1Copy)
        let before = try readV1(v1Copy)
        #expect(!before.isEmpty)

        let after = try await habits(url)

        #expect(after.count == before.count)
        for habit in after {
            let original = try #require(before[habit.id])
            #expect(habit.name == original.name)
            #expect(habit.completedDays == expectedDays(original.dates), "\(habit.name)")
        }
        if fixtureName == "v1-group" {
            // Simülatörde 28 Aralık 2026'da 128 günlük seriyle oluşturulmuştu.
            let yoga = try #require(after.first { $0.name == "Yoga" })
            #expect(yoga.completedDays.count == 128)
            #expect(yoga.completedDays.max() == CalendarDay(year: 2026, month: 12, day: 28))
            #expect(yoga.completedDays.min() == CalendarDay(year: 2026, month: 8, day: 23))
        }
    }

    @Test("Widget opening the store first migrates it once and correctly")
    func widgetOpensFirst() async throws {
        let running = V1Habit(name: "Running", dates: midnights([0, 1, 2]))
        try writeV1([running], to: locations.groupStore!)
        // Eski sürümün geçişi zaten tamamlanmış: işaret var.
        try FileManager.default.createDirectory(at: locations.migrationMarker!.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("1".utf8).write(to: locations.migrationMarker!)

        let widgetURL = try #require(HabitStore.storeURL(for: .widget, locations: locations))
        let seenByWidget = try await habits(widgetURL)
        #expect(seenByWidget.map(\.completedDays) == [expectedDays(running.dates)])

        let appURL = try #require(HabitStore.storeURL(for: .app, locations: locations))
        #expect(appURL == widgetURL)
        let seenByApp = try await habits(appURL)
        #expect(seenByApp.count == 1)
        #expect(seenByApp[0].completedDays == expectedDays(running.dates))
        #expect(seenByApp[0].currentStreak() == 3)
    }

    @Test("Interrupted day conversion is completed when the store opens again")
    func interruptedConversion() throws {
        let url = locations.groupStore!
        let unconverted = midnights([0, 1])
        let backupOnly = midnights([9])
        do {
            let context = ModelContext(try HabitStore.makeContainer(at: url))
            // Geçiş yarıda kalmış gibi: biri dönüşmemiş, biri dönüşmüş.
            let pending = HabitEntity(id: UUID(), name: "Pending", details: "", icon: "star", colorRaw: "green", createdAt: .now, completionDays: [])
            pending.completionDates = unconverted
            pending.daysMigrated = false
            let done = HabitEntity(id: UUID(), name: "Done", details: "", icon: "star", colorRaw: "blue", createdAt: .now.addingTimeInterval(1), completionDays: ["2026-01-05"])
            // Dönüşmüş kayıttaki yedek, yeniden uygulanmamalı.
            done.completionDates = backupOnly
            context.insert(pending)
            context.insert(done)
            try context.save()
        }

        let reopened = try entities(url)

        let pending = try #require(reopened.first { $0.name == "Pending" })
        let done = try #require(reopened.first { $0.name == "Done" })
        #expect(pending.daysMigrated)
        #expect(Set(pending.completionDays.compactMap(CalendarDay.init(string:))) == expectedDays(unconverted))
        #expect(pending.completionDates == unconverted)
        #expect(done.completionDays == ["2026-01-05"])
        #expect(done.completionDates == backupOnly)
    }

    @Test("A day removed after migration does not come back from the backup")
    func removedDayStaysRemoved() async throws {
        let running = V1Habit(name: "Running", dates: midnights([0, 1, 2]))
        let url = locations.groupStore!
        try writeV1([running], to: url)
        let repository = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))

        try await repository.toggleCompletion(id: running.id, on: .now)

        for _ in 0..<3 {
            let habit = try #require(try await habits(url).first)
            #expect(habit.completedDays == expectedDays(Array(running.dates.dropFirst())))
        }
        let entity = try #require(try entities(url).first)
        #expect(Set(entity.completionDates) == Set(running.dates), "backup still holds the removed day")
    }

    @Test("Pre-App Group store migrates to the new schema and its files stay byte for byte")
    func legacyStoreToV2() async throws {
        let running = V1Habit(name: "Running", dates: midnights([0, 1, 4]))
        let reading = V1Habit(name: "Reading", dates: midnights([2]))
        // NEDEN başka yerde yazıp kopyalamak? Yazan container'ın SQLite bağlantısı geç kapanıp
        // -wal/-shm'ye dokunabiliyor; eski konumdaki dosyaları testin kendisi açık tutmasın.
        let staging = root.appending(path: "Staging/default.store")
        try writeV1([running, reading], to: staging)
        try FileManager.default.createDirectory(at: locations.legacyStore.deletingLastPathComponent(), withIntermediateDirectories: true)
        for suffix in ["", "-wal", "-shm"] where FileManager.default.fileExists(atPath: staging.path + suffix) {
            try FileManager.default.copyItem(atPath: staging.path + suffix, toPath: locations.legacyStore.path + suffix)
        }
        let before = try hashes(of: locations.legacyStore)
        #expect(before.count >= 1)

        let url = StoreMigrator().migrateIfNeeded(locations)

        #expect(url == locations.groupStore)
        #expect(try hashes(of: locations.legacyStore) == before)
        let migrated = try await habits(url)
        #expect(Set(migrated.map(\.id)) == [running.id, reading.id])
        #expect(migrated.first { $0.id == running.id }?.completedDays == expectedDays(running.dates))
        #expect(migrated.first { $0.id == reading.id }?.completedDays == expectedDays(reading.dates))
    }

    @Test("New habits are stored as converted days")
    func newHabitsAreConverted() async throws {
        let url = locations.groupStore!
        let repository = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))
        let habit = Habit(name: "Water", icon: "drop", color: .blue, completions: Set(midnights([0])))
        try await repository.saveHabit(habit)

        let entity = try #require(try entities(url).first)
        #expect(entity.daysMigrated)
        #expect(entity.completionDates.isEmpty)
        #expect(entity.completionDays == [CalendarDay.today().string])
    }
}
