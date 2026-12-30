//
//  AppConfig.swift
//  HabitKit
//

import Foundation

nonisolated enum AppConfig {
    /// Pro'nun tek anahtarı. false: alışkanlık sınırı yok, paywall açılmaz, ürünler yüklenmez.
    // NEDEN kod değil ayar? İlk sürüm ücretsiz; StoreKit kodu ve testleri sonraki sürüm için duruyor.
    static let isProEnabled = false

    static let baseURLEnvironmentKey = "HABIT_API_BASE_URL"
    static let baseURLInfoKey = "HabitAPIBaseURL"

    /// Info.plist'teki "PrivacyPolicyURL"; boşsa link gösterilmez.
    static var privacyPolicyURL: URL? {
        url(info: Bundle.main.infoDictionary, key: "PrivacyPolicyURL")
    }

    /// Info.plist'teki "TermsOfUseURL"; boşsa Apple'ın standart lisans sözleşmesi (EULA).
    static var termsOfUseURL: URL {
        url(info: Bundle.main.infoDictionary, key: "TermsOfUseURL")
            ?? URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    }

    static func url(info: [String: Any]?, key: String) -> URL? {
        guard let raw = (info?[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host() != nil else { return nil }
        return url
    }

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
