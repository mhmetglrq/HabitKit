//
//  SuggestionDTO.swift
//  HabitKit
//

import Foundation

nonisolated struct SuggestionRequestDTO: Encodable {
    let count: Int
    let goal: String?
    let language: String
    let habits: [HabitDTO]

    nonisolated struct HabitDTO: Encodable {
        let name: String
        let completedDays: Int
        let totalDays: Int

        private enum CodingKeys: String, CodingKey {
            case name, completedDays = "completed_days", totalDays = "total_days"
        }
    }

    private enum CodingKeys: String, CodingKey { case count, goal, language, habits }

    // NEDEN elle encode? Otomatik Encodable nil alanı tamamen atlar; backend sözleşmesi
    // ise "goal" anahtarının her zaman olmasını, yoksa null olmasını bekliyor.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(count, forKey: .count)
        if let goal {
            try container.encode(goal, forKey: .goal)
        } else {
            try container.encodeNil(forKey: .goal)
        }
        try container.encode(language, forKey: .language)
        try container.encode(habits, forKey: .habits)
    }
}

nonisolated struct SuggestionsResponseDTO: Decodable {
    let suggestions: [SuggestionDTO]
    let supportMessage: String?

    private enum CodingKeys: String, CodingKey {
        case suggestions, supportMessage = "support_message"
    }

    // NEDEN? Destek mesajı gelince öneri listesi boş, hatta eksik olabilir.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        suggestions = try container.decodeIfPresent([SuggestionDTO].self, forKey: .suggestions) ?? []
        supportMessage = try container.decodeIfPresent(String.self, forKey: .supportMessage)
    }
}

// NEDEN çoğu alan opsiyonel? Yanıtı bir LLM üretiyor; tek bir eksik alan yüzünden bütün
// listeyi atmak yerine o alanı varsayılanla dolduruyoruz. İsim yoksa öneri anlamsız, atılır.
nonisolated struct SuggestionDTO: Decodable {
    let name: String?
    let icon: String?
    let color: String?
    let description: String?
    let reason: String?
    let sources: [String]?
}

extension SuggestionDTO {
    func toDomain(symbolValidator: SymbolValidator) -> HabitSuggestion? {
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmedName.isEmpty else { return nil }

        return HabitSuggestion(
            name: trimmedName,
            details: description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            icon: symbolValidator.resolve(icon),
            color: HexColorMapper.nearestColor(to: color),
            reason: reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            sources: Self.sourceURLs(sources)
        )
    }

    /// Sadece http(s) ve alan adı olan adresler, alan adı başına bir tane.
    static func sourceURLs(_ raw: [String]?) -> [URL] {
        var hosts = Set<String>()
        return (raw ?? []).compactMap { string in
            guard let url = URL(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
                  let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
                  let host = url.host()?.lowercased(), !host.isEmpty,
                  hosts.insert(host).inserted else { return nil }
            return url
        }
    }
}
