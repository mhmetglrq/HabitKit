//
//  HabitSuggestionService.swift
//  HabitKit
//

import Foundation

nonisolated enum HabitSuggestionError: Error, Equatable, Sendable {
    /// Sunucu çalışıyor ama LLM cevap üretemedi (HTTP 503).
    case serviceUnavailable
    /// Sunucu isteği reddetti (HTTP 422), örneğin çok uzun bir hedef.
    case invalidRequest
    case timedOut
    case invalidResponse
    case network
    /// Bugünün AI hakkı bitti (HTTP 429).
    case dailyLimitReached
    /// Kullanıcı AI önerilerine izin vermedi; istek gönderilmedi.
    case consentRequired
}

/// Bir öneri cevabı ve sunucunun bildirdiği bugünkü kalan hak.
nonisolated struct HabitSuggestionBatch: Equatable, Sendable {
    var suggestions: [HabitSuggestion]
    /// "X-Quota-Remaining" başlığı; yoksa nil ve hiçbir şey gösterilmez.
    var remainingToday: Int?
    /// Hedef ya da alışkanlıklar destek gerektiriyorsa sunucu öneri yerine bunu gönderir.
    var supportMessage: String? = nil
}

/// Sunucuya giden her şey. Notlar, ikon, renk, tarihler ve hatırlatıcılar gitmez.
nonisolated struct HabitSuggestionRequest: Equatable, Sendable {
    var count: Int
    var goal: String?
    /// Uygulamanın arayüz dili, ör. "en".
    var language: String
    var habits: [HabitActivity]
}

/// Bir alışkanlığın son 7 gündeki yapılma özeti.
nonisolated struct HabitActivity: Equatable, Sendable {
    var name: String
    var completedDays: Int
    var totalDays: Int

    static let maxCount = 30
    static let nameMaxLength = 100
    static let windowDays = 7

    /// Arşivlenmemiş ilk 30 alışkanlık, listedeki sırayla.
    // Günlük: son 7 günde takip başladıktan sonraki günler. Haftalık hedef: min(yapılan, hedef) / hedef.
    // Duraklatılmış: 0/0.
    static func summaries(of habits: [Habit], today: Date = .now, calendar: Calendar = .current) -> [HabitActivity] {
        let todayDay = CalendarDay(today, timeZone: calendar.timeZone)
        let windowStart = todayDay.adding(days: -(windowDays - 1))
        return habits.lazy
            .filter { !$0.isArchived }
            .compactMap { habit -> HabitActivity? in
                let name = habit.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(unicodeScalars: nameMaxLength)
                guard !name.isEmpty else { return nil }
                if habit.isPaused(on: todayDay) {
                    return HabitActivity(name: name, completedDays: 0, totalDays: 0)
                }
                switch habit.goal {
                case .everyDay:
                    let start = max(windowStart, habit.trackingStartDay(today: today, calendar: calendar))
                    guard start <= todayDay else { return HabitActivity(name: name, completedDays: 0, totalDays: 0) }
                    let done = habit.completedDays.count(where: { $0 >= start && $0 <= todayDay })
                    return HabitActivity(name: name, completedDays: done, totalDays: start.days(to: todayDay) + 1)
                case .timesPerWeek(let target):
                    let done = habit.completedDays.count(where: { $0 >= windowStart && $0 <= todayDay })
                    return HabitActivity(name: name, completedDays: min(done, target), totalDays: target)
                }
            }
            .prefix(maxCount)
            .map { $0 }
    }
}

nonisolated enum HabitSuggestionPolicy {
    static let suggestionCount = 3
    // Backend daha uzun hedefleri 422 ile reddediyor; istemci aynı sınırı uygular.
    static let goalMaxLength = 300
}

@MainActor
protocol HabitSuggestionService {
    func suggestions(for request: HabitSuggestionRequest) async throws -> HabitSuggestionBatch
}

/// Kullanıcının AI önerilerine verdiği izin. Ayarlar'dan geri alınabilir.
@MainActor
protocol AIConsentStore: AnyObject {
    var isAllowed: Bool { get set }
}

/// İzin yoksa isteği hiç göndermez.
// NEDEN ayrı bir katman? İzin kontrolü ekranlardan bağımsız olsun: hangi yoldan çağrılırsa
// çağrılsın sunucuya izinsiz istek gitmesin.
@MainActor
final class ConsentGatedSuggestionService: HabitSuggestionService {
    private let base: HabitSuggestionService
    private let consent: AIConsentStore

    init(base: HabitSuggestionService, consent: AIConsentStore) {
        self.base = base
        self.consent = consent
    }

    func suggestions(for request: HabitSuggestionRequest) async throws -> HabitSuggestionBatch {
        guard consent.isAllowed else { throw HabitSuggestionError.consentRequired }
        return try await base.suggestions(for: request)
    }
}

extension String {
    /// Sunucunun saydığı birim (Python len: Unicode scalar) ile sınır; karakteri ortadan bölmez.
    // NEDEN Character değil? Bir emoji tek Character ama birkaç scalar olabilir; Character'a
    // göre kırpılan metin sunucunun sınırını aşıp 422 alırdı.
    nonisolated func prefix(unicodeScalars limit: Int) -> String {
        var result = ""
        var used = 0
        for character in self {
            let size = character.unicodeScalars.count
            guard used + size <= limit else { break }
            result.append(character)
            used += size
        }
        return result
    }

    nonisolated var unicodeScalarCount: Int { unicodeScalars.count }
}
