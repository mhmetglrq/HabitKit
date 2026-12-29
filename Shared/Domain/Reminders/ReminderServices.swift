//
//  ReminderServices.swift
//  HabitKit
//

import Foundation

nonisolated enum NotificationAuthorization: Sendable {
    case notDetermined
    case denied
    case authorized
}

/// Bildirim izni. Domain sistem çerçevesini bilmesin diye protokol.
@MainActor
protocol NotificationPermission: AnyObject {
    func status() async -> NotificationAuthorization
    /// İzin penceresini gösterir; verildiyse true.
    func request() async -> Bool
}

/// Sadece bu uygulamanın hatırlatıcı bildirimlerini (`reminder.` önekli) yönetir.
@MainActor
protocol ReminderScheduling: AnyObject {
    /// Bekleyen hatırlatıcılar: id → imza.
    func pendingReminders() async -> [String: String]
    /// Gösterilmiş ve bildirim merkezinde duran hatırlatıcıların id'leri.
    func deliveredReminderIDs() async -> [String]
    /// Aynı id'li bekleyen bildirim varsa yerine geçer.
    func schedule(_ reminders: [PlannedReminder]) async
    func cancelPending(ids: [String]) async
    func removeDelivered(ids: [String]) async
}
