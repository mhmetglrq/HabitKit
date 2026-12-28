//
//  BackgroundRefresh.swift
//  HabitKit
//

import BackgroundTasks
import Foundation
import OSLog

/// Günde bir arka plan yenilemesi: uygulama açılmasa da hatırlatıcı penceresi ileri kaysın.
enum BackgroundRefresh {
    /// Config/*-Info.plist'teki BGTaskSchedulerPermittedIdentifiers ile aynı olmalı.
    static let identifier = "com.nevereverstudio.HabitKit.refresh-reminders"
    private static let logger = Logger(subsystem: "com.nevereverstudio.HabitKit", category: "BackgroundRefresh")

    static func schedule(now: Date = .now) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = now.addingTimeInterval(12 * 60 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Simülatörde ve Arka Planda Yenileme kapalıyken hata verir; açılışta eşitleme yine çalışır.
            logger.notice("Background refresh not scheduled: \(error.localizedDescription, privacy: .public)")
        }
    }
}
