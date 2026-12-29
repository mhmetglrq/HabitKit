//
//  UserNotificationScheduler.swift
//  HabitKit
//

import Foundation
import OSLog
import UserNotifications

/// Bildirim kategorisi ve aksiyon kimlikleri; uygulama delegesi de bunları okur.
nonisolated enum ReminderNotification {
    static let category = "HABIT_REMINDER"
    static let markDoneAction = "MARK_DONE"
    static let habitIDKey = "habitID"
    static let dayKey = "day"
    static let signatureKey = "signature"

    static func registerCategories(center: UNUserNotificationCenter = .current()) {
        // NEDEN seçeneksiz? Aksiyon uygulamayı öne getirmeden arka planda çalışsın.
        let markDone = UNNotificationAction(identifier: markDoneAction, title: "Mark done", options: [])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: category, actions: [markDone], intentIdentifiers: [], options: [])
        ])
    }

    /// Tetikleme anı: o günün o saati, cihazın yerel saatinde.
    // NEDEN takvim açıkça miladi? DateComponents'te takvim yoksa tetikleyici cihazın takvimini
    // kullanır; Budist takvimli cihazda 2026 yılı 1483 olarak yorumlanırdı.
    static func triggerComponents(for reminder: PlannedReminder) -> DateComponents {
        DateComponents(calendar: Calendar(identifier: .gregorian),
                       year: reminder.day.year, month: reminder.day.month, day: reminder.day.day,
                       hour: reminder.hour, minute: reminder.minute)
    }
}

/// UNUserNotificationCenter üzerinden izin ve hatırlatıcılar. Widget uzantısında da çalışır.
@MainActor
final class UserNotificationScheduler: ReminderScheduling, NotificationPermission {
    private let center: UNUserNotificationCenter
    private static let logger = Logger(subsystem: "com.nevereverstudio.HabitKit", category: "Reminders")

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func status() async -> NotificationAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized
        }
    }

    func request() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            Self.logger.error("Notification permission request failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func pendingReminders() async -> [String: String] {
        let requests = await center.pendingNotificationRequests()
        var result: [String: String] = [:]
        for request in requests where request.identifier.hasPrefix(ReminderPlanner.idPrefix) {
            result[request.identifier] = request.content.userInfo[ReminderNotification.signatureKey] as? String ?? ""
        }
        return result
    }

    func deliveredReminderIDs() async -> [String] {
        await center.deliveredNotifications()
            .map(\.request.identifier)
            .filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
    }

    func schedule(_ reminders: [PlannedReminder]) async {
        // İzin Ayarlar'dan kapatıldıysa her eşitlemede 60 başarısız istek göndermeye gerek yok;
        // izin açılınca bir sonraki eşitleme (öne geliş) hepsini kurar.
        guard await status() != .denied else {
            Self.logger.notice("Notifications are off; \(reminders.count, privacy: .public) reminders not scheduled")
            return
        }
        var failures = 0
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.body = reminder.body
            content.sound = .default
            content.categoryIdentifier = ReminderNotification.category
            content.threadIdentifier = reminder.habitID.uuidString
            content.userInfo = [
                ReminderNotification.habitIDKey: reminder.habitID.uuidString,
                ReminderNotification.dayKey: reminder.day.string,
                ReminderNotification.signatureKey: reminder.signature,
            ]
            let trigger = UNCalendarNotificationTrigger(dateMatching: ReminderNotification.triggerComponents(for: reminder), repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
            } catch {
                // İzin sonradan kapatılmış olabilir: çökme yok, bir sonraki eşitleme yeniden dener.
                failures += 1
            }
        }
        Self.logger.notice("Scheduled \(reminders.count - failures, privacy: .public) reminders, \(failures, privacy: .public) failed, in \(ProcessInfo.processInfo.processName, privacy: .public)")
    }

    func cancelPending(ids: [String]) async {
        center.removePendingNotificationRequests(withIdentifiers: ids)
        Self.logger.notice("Cancelled reminders \(ids.joined(separator: ","), privacy: .public) in \(ProcessInfo.processInfo.processName, privacy: .public)")
    }

    func removeDelivered(ids: [String]) async {
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }
}
