//
//  FakeReminderServices.swift
//  HabitKitTests
//

import Foundation
@testable import HabitKit

@MainActor
final class FakeNotificationPermission: NotificationPermission {
    var current: NotificationAuthorization
    var grantsOnRequest: Bool
    private(set) var requestCount = 0

    init(status: NotificationAuthorization = .authorized, grantsOnRequest: Bool = true) {
        current = status
        self.grantsOnRequest = grantsOnRequest
    }

    func status() async -> NotificationAuthorization { current }

    func request() async -> Bool {
        requestCount += 1
        current = grantsOnRequest ? .authorized : .denied
        return grantsOnRequest
    }
}

/// Bekleyen ve gösterilmiş bildirimleri bellekte tutar; başka uygulama bildirimleri de eklenebilir.
@MainActor
final class FakeReminderScheduler: ReminderScheduling {
    /// id → imza; `reminder.` öneki olmayanlar da burada (sistemin başka istekleri gibi).
    var pending: [String: String] = [:]
    var delivered: [String] = []
    private(set) var scheduledBatches: [[PlannedReminder]] = []

    func pendingReminders() async -> [String: String] {
        pending.filter { $0.key.hasPrefix(ReminderPlanner.idPrefix) }
    }

    func deliveredReminderIDs() async -> [String] {
        delivered.filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
    }

    func schedule(_ reminders: [PlannedReminder]) async {
        scheduledBatches.append(reminders)
        for reminder in reminders { pending[reminder.id] = reminder.signature }
    }

    func cancelPending(ids: [String]) async {
        for id in ids { pending[id] = nil }
    }

    func removeDelivered(ids: [String]) async {
        delivered.removeAll { ids.contains($0) }
    }
}
