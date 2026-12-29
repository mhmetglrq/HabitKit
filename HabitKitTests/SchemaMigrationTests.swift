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

    /// V2 store'u V2 şemasıyla okur (V3 geçişinden önceki gerçek değerler).
    private func readV2(_ url: URL) throws -> [Habit] {
        let schema = Schema(versionedSchema: HabitSchemaV2.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        return try ModelContext(container).fetch(FetchDescriptor<HabitSchemaV2.HabitEntity>(sortBy: [SortDescriptor(\.createdAt)])).map(Self.domain)
    }

    /// V2/V3 kaydının alanları, güncel eşlemeyle aynı kurallarla.
    private static func domain(_ entity: HabitSchemaV2.HabitEntity) -> Habit {
        Habit(id: entity.id, name: entity.name, details: entity.details, icon: entity.icon,
              color: HabitColor(rawValue: entity.colorRaw) ?? .blue, createdAt: entity.createdAt,
              completedDays: Set(entity.completionDays.compactMap(CalendarDay.init(string:))),
              reminder: Reminder(minutesOfDay: entity.reminderMinutes, weekdayMask: entity.reminderWeekdays),
              goal: HabitGoal(weeklyTarget: entity.weeklyTarget),
              pauses: zip(entity.pauseStarts, entity.pauseEnds).compactMap { start, end in
                  CalendarDay(string: start).map { PausePeriod(start: $0, end: CalendarDay(string: end)) }
              }.sorted { $0.start < $1.start })
    }

    /// V3 store'u V3 şemasıyla okur (V4 geçişinden önceki ham değerler).
    private func readV3(_ url: URL) throws -> (habits: [HabitSchemaV2.HabitEntity], kilims: [HabitSchemaV3.KilimWeekEntity], container: ModelContainer) {
        let schema = Schema(versionedSchema: HabitSchemaV3.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = ModelContext(container)
        return (try context.fetch(FetchDescriptor<HabitSchemaV2.HabitEntity>(sortBy: [SortDescriptor(\.createdAt)])),
                try context.fetch(FetchDescriptor<HabitSchemaV3.KilimWeekEntity>(sortBy: [SortDescriptor(\.weekStart)])),
                container)
    }

    private func kilimWeeks(_ url: URL) throws -> [KilimWeekEntity] {
        try ModelContext(HabitStore.makeContainer(at: url)).fetch(FetchDescriptor<KilimWeekEntity>())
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

    @Test("The V2 store from the simulator moves to V3 with habits, days, goals, pauses and reminders unchanged")
    func v2ToV3() async throws {
        let url = root.appending(path: "v2/HabitKit.store")
        let v2Copy = root.appending(path: "v2-copy/HabitKit.store")
        try fixture("v2-group", to: url)
        try fixture("v2-group", to: v2Copy)
        let before = try readV2(v2Copy)
        #expect(before.count == 5)
        #expect(before.contains { $0.goal == .timesPerWeek(3) })
        #expect(before.contains { !$0.pauses.isEmpty })

        let after = try await habits(url)

        #expect(after == before)
        let calendar = Calendar.current
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 12))!
        for (old, new) in zip(before, after) {
            #expect(old.currentStreak(today: today) == new.currentStreak(today: today), "\(new.name)")
            #expect(old.longestStreak(today: today) == new.longestStreak(today: today), "\(new.name)")
        }
        // Yeni tablo boş başlar ve yazılabilir.
        #expect(try kilimWeeks(url).isEmpty)
        let context = ModelContext(try HabitStore.makeContainer(at: url))
        context.insert(KilimWeekEntity(weekStart: "2026-12-21", patternID: "eye", wovenCells: [9, 9, 9, 9, 9, 9, 9]))
        try context.save()
        #expect(try kilimWeeks(url).map(\.wovenCells) == [[9, 9, 9, 9, 9, 9, 9]])
        #expect(try await habits(url) == before)
    }

    @Test("The real V3 store from the simulator moves to V4 with every field and kilim byte for byte")
    func v3ToV4() async throws {
        let url = root.appending(path: "v3/HabitKit.store")
        let v3Copy = root.appending(path: "v3-copy/HabitKit.store")
        try fixture("v3-group", to: url)
        try fixture("v3-group", to: v3Copy)
        let (oldHabits, oldKilims, oldContainer) = try readV3(v3Copy)
        #expect(oldHabits.count == 5)
        #expect(oldKilims.count == 12)
        #expect(oldHabits.contains { !$0.pauseStarts.isEmpty })
        #expect(oldHabits.contains { $0.reminderMinutes >= 0 })
        #expect(oldHabits.contains { $0.weeklyTarget < 7 })

        let newHabits = try entities(url)
        let newKilims = try kilimWeeks(url).sorted { $0.weekStart < $1.weekStart }

        // Ham alanlar birebir.
        #expect(newHabits.count == oldHabits.count)
        for (old, new) in zip(oldHabits, newHabits) {
            #expect(new.id == old.id)
            #expect(new.name == old.name)
            #expect(new.details == old.details)
            #expect(new.icon == old.icon)
            #expect(new.colorRaw == old.colorRaw)
            #expect(new.createdAt == old.createdAt)
            #expect(new.completionDates == old.completionDates)
            #expect(new.completionDays == old.completionDays)
            #expect(new.daysMigrated == old.daysMigrated)
            #expect(new.reminderMinutes == old.reminderMinutes)
            #expect(new.reminderWeekdays == old.reminderWeekdays)
            #expect(new.weeklyTarget == old.weeklyTarget)
            #expect(new.pauseStarts == old.pauseStarts)
            #expect(new.pauseEnds == old.pauseEnds)
            #expect(new.sortOrder == 0)
            #expect(new.archivedDay.isEmpty)
        }
        #expect(newKilims.count == oldKilims.count)
        for (old, new) in zip(oldKilims, newKilims) {
            #expect(new.weekStart == old.weekStart)
            #expect(new.patternID == old.patternID)
            #expect(new.wovenCells == old.wovenCells)
            #expect(new.savedAt == old.savedAt)
        }

        // Domain: aynı alışkanlıklar, aynı sıra, aynı seriler; hiçbiri arşivde değil.
        let before = oldHabits.map(Self.domain)
        let after = try await habits(url)
        #expect(after == before)
        let today = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 12))!
        for (old, new) in zip(before, after) {
            #expect(old.currentStreak(today: today) == new.currentStreak(today: today), "\(new.name)")
            #expect(old.longestStreak(today: today) == new.longestStreak(today: today), "\(new.name)")
        }
        _ = oldContainer
    }

    @Test("V4 store keeps the order and archive written by the app")
    func v4OrderAndArchive() async throws {
        let url = root.appending(path: "v4/HabitKit.store")
        try fixture("v3-group", to: url)
        let repository = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))
        let original = try await repository.fetchHabits()
        let reversed = original.map(\.id).reversed() as [UUID]
        try await repository.reorderHabits(reversed)
        try await repository.setArchived(CalendarDay(year: 2026, month: 12, day: 29), pauses: original[0].pauses, id: original[0].id)

        let reopened = try await habits(url)
        #expect(reopened.map(\.id) == reversed)
        #expect(reopened.first { $0.id == original[0].id }?.archivedOn == CalendarDay(year: 2026, month: 12, day: 29))
        #expect(reopened.filter(\.isArchived).count == 1)
        // Kilimlere dokunulmadı.
        #expect(try kilimWeeks(url).count == 12)
    }

    @Test("Real V1 stores reach the current schema in one go", arguments: ["v1-group", "v1-legacy"])
    func v1ToV3(fixtureName: String) async throws {
        let url = root.appending(path: "\(fixtureName)-v3/HabitKit.store")
        try fixture(fixtureName, to: url)
        let after = try await habits(url)
        #expect(!after.isEmpty)
        #expect(try kilimWeeks(url).isEmpty)
    }

    @Test("Widget opening a V2 group store first moves it to V3 once; the app sees the same data")
    func widgetOpensV2First() async throws {
        let groupURL = locations.groupStore!
        try fixture("v2-group", to: groupURL)
        let v2Copy = root.appending(path: "v2-widget-copy/HabitKit.store")
        try fixture("v2-group", to: v2Copy)
        let before = try readV2(v2Copy)
        try Data("1".utf8).write(to: locations.migrationMarker!)

        let widgetURL = try #require(HabitStore.storeURL(for: .widget, locations: locations))
        #expect(try await habits(widgetURL) == before)
        let appURL = try #require(HabitStore.storeURL(for: .app, locations: locations))
        #expect(appURL == widgetURL)
        #expect(try await habits(appURL) == before)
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
