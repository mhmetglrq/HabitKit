//
//  AutoBackup.swift
//  HabitKit
//

import Foundation
import OSLog

/// iCloud Drive'a günde bir yedek; son 7 yedek kalır.
// NEDEN klasör dışarıdan? iCloud kapalıyken (ya da simülatörde, testlerde) klasör yok; o zaman
// hiçbir şey yapılmaz ve uygulama normal çalışır. Testler geçici bir klasör verir.
@MainActor
final class AutoBackup {
    nonisolated static let keepCount = 7
    nonisolated static let filePrefix = "Kilim-backup-"

    private let store: BackupStore
    /// Yedek klasörü; iCloud kapalıysa nil. Ana thread'de çağrılmaz.
    private let folder: @Sendable () -> URL?
    private let now: () -> Date
    private var running = false
    private static let logger = Logger(subsystem: "com.nevereverstudio.HabitKit", category: "AutoBackup")

    init(store: BackupStore, folder: @escaping @Sendable () -> URL?, now: @escaping () -> Date = { .now }) {
        self.store = store
        self.folder = folder
        self.now = now
    }

    /// Ayarlar ekranındaki durum.
    enum Status: Equatable {
        case unavailable
        case none
        case last(Date)
    }

    /// iCloud Drive'daki uygulama klasörü (Documents/Backups). Kapalıysa nil.
    nonisolated static func iCloudFolder() -> URL? {
        // NEDEN nil identifier? Entitlement'taki ilk container. Yoksa (iCloud kapalı, oturum yok,
        // capability eklenmemiş) nil döner.
        FileManager.default.url(forUbiquityContainerIdentifier: nil)?
            .appending(path: "Documents/Backups", directoryHint: .isDirectory)
    }

    /// Bugünün yedeği yoksa yazar, fazlaları siler. Yazdıysa true.
    @discardableResult
    func runIfNeeded() async -> Bool {
        guard !running else { return false }
        running = true
        defer { running = false }

        let folder = self.folder
        guard let url = await Task.detached(operation: { folder() }).value else { return false }
        let day = CalendarDay(now())
        let name = "\(Self.filePrefix)\(day.string).json"
        do {
            let existing = try await Task.detached { try Self.backups(in: url) }.value
            guard !existing.contains(where: { $0.lastPathComponent == name }) else { return false }
            let data = try await store.snapshot(now: now()).encoded()
            try await Task.detached {
                try Self.write(data, to: url.appending(path: name), folder: url)
                try Self.prune(in: url)
            }.value
            return true
        } catch {
            // Yedek alınamaması uygulamayı durdurmasın; ertesi açılışta yeniden denenir.
            Self.logger.error("Auto backup failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func status() async -> Status {
        let folder = self.folder
        return await Task.detached { () -> Status in
            guard let url = folder() else { return .unavailable }
            guard let newest = (try? Self.backups(in: url))?.last,
                  let day = CalendarDay(string: String(newest.deletingPathExtension().lastPathComponent.dropFirst(AutoBackup.filePrefix.count)))
            else { return .none }
            return .last(day.date())
        }.value
    }

    // MARK: - Dosyalar

    /// Yedekler, eskiden yeniye (ad tarih içerdiği için ad sırası).
    nonisolated static func backups(in folder: URL) throws -> [URL] {
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(filePrefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // NEDEN NSFileCoordinator? iCloud Drive klasöründe sistem de dosyaları okuyup yazıyor.
    nonisolated private static func write(_ data: Data, to file: URL, folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &coordinationError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
    }

    nonisolated static func prune(in folder: URL) throws {
        let all = try backups(in: folder)
        for file in all.dropLast(keepCount) {
            var coordinationError: NSError?
            NSFileCoordinator().coordinate(writingItemAt: file, options: .forDeleting, error: &coordinationError) { url in
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}
