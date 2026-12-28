//
//  DisabledReminderServices.swift
//  HabitKit
//

import Foundation

/// Bellek içi store'da (testler, UI testleri, preview'lar) gerçek bildirim kurulmasın.
@MainActor
final class DisabledReminderScheduler: ReminderScheduling {
    func pendingReminders() async -> [String: String] { [:] }
    func deliveredReminderIDs() async -> [String] { [] }
    func schedule(_ reminders: [PlannedReminder]) async {}
    func cancelPending(ids: [String]) async {}
    func removeDelivered(ids: [String]) async {}
}

/// UI testleri sistem izin penceresine takılmasın: "-ui-testing-notifications denied" gibi.
@MainActor
final class FixedNotificationPermission: NotificationPermission {
    private var current: NotificationAuthorization
    private let grantsOnRequest: Bool

    init(status: NotificationAuthorization, grantsOnRequest: Bool) {
        current = status
        self.grantsOnRequest = grantsOnRequest
    }

    func status() async -> NotificationAuthorization { current }

    func request() async -> Bool {
        current = grantsOnRequest ? .authorized : .denied
        return grantsOnRequest
    }
}
