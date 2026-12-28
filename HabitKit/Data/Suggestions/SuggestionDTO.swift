//
//  SuggestionDTO.swift
//  HabitKit
//

import Foundation

nonisolated struct SuggestionRequestDTO: Encodable {
    let count: Int
    let goal: String?

    private enum CodingKeys: String, CodingKey { case count, goal }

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
    }
}

nonisolated struct SuggestionsResponseDTO: Decodable {
    let suggestions: [SuggestionDTO]
}

// NEDEN çoğu alan opsiyonel? Yanıtı bir LLM üretiyor; tek bir eksik alan yüzünden bütün
// listeyi atmak yerine o alanı varsayılanla dolduruyoruz. İsim yoksa öneri anlamsız, atılır.
nonisolated struct SuggestionDTO: Decodable {
    let name: String?
    let icon: String?
    let color: String?
    let description: String?
    let reason: String?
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
            reason: reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        )
    }
}
