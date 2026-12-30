//
//  RemoteHabitSuggestionService.swift
//  HabitKit
//

import Foundation

final class RemoteHabitSuggestionService: HabitSuggestionService {
    // NEDEN 80 sn? Sunucu OpenAI'a gidip kaynak arıyor; çoğu cevap bir dakikanın altında,
    // URLSession'ın 60 sn'lik varsayılanı yavaş ama geçerli yanıtları yarıda keserdi.
    nonisolated static let timeout: TimeInterval = 80

    private let baseURL: URL
    private let session: URLSession
    private let symbolValidator: SymbolValidator
    private let installID: String

    nonisolated static let installIDHeader = "X-Install-ID"
    nonisolated static let quotaHeader = "X-Quota-Remaining"

    init(baseURL: URL, installID: String, session: URLSession = RemoteHabitSuggestionService.makeSession(),
         symbolValidator: SymbolValidator = .system) {
        self.baseURL = baseURL
        self.installID = installID
        self.session = session
        self.symbolValidator = symbolValidator
    }

    nonisolated static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        return URLSession(configuration: configuration)
    }

    func suggestions(for suggestionRequest: HabitSuggestionRequest) async throws -> HabitSuggestionBatch {
        var request = URLRequest(url: baseURL.appending(path: "api/suggestions"))
        request.httpMethod = "POST"
        request.timeoutInterval = Self.timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // Sunucu günlük hakkı bu kimliğe göre sayar. Kimlik loglanmaz.
        request.setValue(installID, forHTTPHeaderField: Self.installIDHeader)
        request.httpBody = try JSONEncoder().encode(
            SuggestionRequestDTO(
                count: suggestionRequest.count,
                goal: Self.normalizedGoal(suggestionRequest.goal),
                language: suggestionRequest.language,
                habits: suggestionRequest.habits.map {
                    .init(name: $0.name, completedDays: $0.completedDays, totalDays: $0.totalDays)
                }
            )
        )

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            switch error.code {
            // NEDEN CancellationError? Kullanıcı "Cancel"a bastığında bu bir hata değil;
            // ViewModel iptali ayırt edip hata ekranı göstermesin.
            case .cancelled: throw CancellationError()
            case .timedOut: throw HabitSuggestionError.timedOut
            default: throw HabitSuggestionError.network
            }
        }

        guard let http = response as? HTTPURLResponse else {
            throw HabitSuggestionError.invalidResponse
        }
        switch http.statusCode {
        case 200..<300: break
        case 422: throw HabitSuggestionError.invalidRequest
        case 429: throw HabitSuggestionError.dailyLimitReached
        case 503: throw HabitSuggestionError.serviceUnavailable
        default: throw HabitSuggestionError.invalidResponse
        }

        do {
            let decoded = try JSONDecoder().decode(SuggestionsResponseDTO.self, from: data)
            let support = decoded.supportMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
            return HabitSuggestionBatch(
                suggestions: decoded.suggestions.compactMap { $0.toDomain(symbolValidator: symbolValidator) },
                remainingToday: Self.remaining(from: http),
                supportMessage: support?.isEmpty == false ? support : nil
            )
        } catch {
            throw HabitSuggestionError.invalidResponse
        }
    }

    /// Başlık yoksa ya da sayı değilse nil.
    nonisolated static func remaining(from response: HTTPURLResponse) -> Int? {
        guard let raw = response.value(forHTTPHeaderField: quotaHeader)?.trimmingCharacters(in: .whitespaces),
              let value = Int(raw), value >= 0 else { return nil }
        return value
    }

    /// Uygulamanın arayüz dili; sunucunun kabul ettiği biçimde değilse "en".
    nonisolated static func appLanguage(_ bundle: Bundle = .main) -> String {
        let language = bundle.preferredLocalizations.first ?? "en"
        let valid = language.wholeMatch(of: /[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*/) != nil
        return valid ? language : "en"
    }

    /// Boş hedef null olarak gider; uzun hedef backend'in 422'sine takılmasın diye kırpılır.
    static func normalizedGoal(_ goal: String?) -> String? {
        guard let trimmed = goal?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed.prefix(unicodeScalars: HabitSuggestionPolicy.goalMaxLength)
    }
}
