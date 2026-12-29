//
//  AppDelegate.swift
//  HabitKit
//

import UIKit
import UserNotifications

/// Bildirim delegesi: "Mark done" aksiyonu ve bildirime dokunma.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// HabitKitApp init'te verir; App, delege çağrılarından önce kurulur.
    @MainActor static var container: AppContainer?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // NEDEN burada? Arka planda gelen aksiyonun teslim edilmesi için delege açılış bitmeden kurulmalı.
        UNUserNotificationCenter.current().delegate = self
        ReminderNotification.registerCategories()
        return true
    }

    // Uygulama öndeyken de bildirim görünsün.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let userInfo = response.notification.request.content.userInfo
        guard let raw = userInfo[ReminderNotification.habitIDKey] as? String, let id = UUID(uuidString: raw) else { return }
        let day = (userInfo[ReminderNotification.dayKey] as? String).flatMap(CalendarDay.init(string:))

        await MainActor.run { () -> Task<Void, Never>? in
            guard let container = Self.container else { return nil }
            switch response.actionIdentifier {
            case ReminderNotification.markDoneAction:
                return Task { await container.markDoneFromNotification(habitID: id, day: day) }
            case UNNotificationDefaultActionIdentifier:
                container.deepLinks.pending = .habit(id)
                return nil
            default:
                return nil
            }
        }?.value
    }
}
