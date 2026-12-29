//
//  HabitColors.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation

nonisolated enum HabitColor: String, CaseIterable, Codable, Sendable {
    case red, orange, yellow, green, mint, blue, indigo, purple, pink

    /// Yeni alışkanlıklara önerilen renklerin sırası.
    // NEDEN ayrı bir sıra? Paletin gösterim sırası (allCases) renk çemberini izliyor; öneride ise
    // kırmızı en sonda: ilk alışkanlığın formu kırmızı zeminde açılınca hata ekranı gibi duruyordu.
    // Ardışık öneriler birbirinden belirgin ayrılsın diye komşu tonlar art arda gelmiyor.
    static let suggestionOrder: [HabitColor] = [.green, .blue, .purple, .orange, .mint, .pink, .indigo, .yellow, .red]

    /// Yeni alışkanlık için varsayılan renk: öneri sırasında henüz kullanılmayan ilk renk,
    /// hepsi kullanılmışsa en az kullanılan (eşitlikte sırada önce gelen).
    // NEDEN? Aynı renkli kartlar ve widget satırları yan yana gelince birbirinden ayrılmıyor.
    static func suggested(avoiding used: [HabitColor]) -> HabitColor {
        let counts = Dictionary(used.map { ($0, 1) }, uniquingKeysWith: +)
        // min(by:) eşitlikte ilk elemanı döndürür.
        return suggestionOrder.min { counts[$0, default: 0] < counts[$1, default: 0] } ?? .green
    }
}
