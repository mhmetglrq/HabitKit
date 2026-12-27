//
//  AppConfig.swift
//  HabitKit
//

import Foundation

nonisolated enum AppConfig {
    static let baseURLEnvironmentKey = "HABIT_API_BASE_URL"
    static let baseURLInfoKey = "HabitAPIBaseURL"

    /// nil ise öneri özelliği kapalıdır (ör. Release'te henüz sunucu yok).
    static var suggestionsBaseURL: URL? {
        resolveBaseURL(
            environment: ProcessInfo.processInfo.environment,
            info: Bundle.main.infoDictionary
        )
    }

    // NEDEN önce ortam değişkeni? Gerçek cihazda localhost Mac'i göstermez; scheme'e
    // Mac'in IP'sini yazarak plist'e dokunmadan test edilebilsin.
    static func resolveBaseURL(environment: [String: String], info: [String: Any]?) -> URL? {
        let raw = environment[baseURLEnvironmentKey] ?? info?[baseURLInfoKey] as? String
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              url.host() != nil
        else { return nil }
        return url
    }
}
