//
//  HabitColors.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation

nonisolated enum HabitColor: String, CaseIterable, Codable, Sendable {
    case red, orange, yellow, green, mint, blue, indigo, purple, pink

    /// Yeni alışkanlık için varsayılan renk: sıradaki henüz kullanılmayan ilk renk,
    /// hepsi kullanılmışsa en az kullanılan (eşitlikte sırada önce gelen).
    // NEDEN? Aynı renkli kartlar ve widget satırları yan yana gelince birbirinden ayrılmıyor.
    static func suggested(avoiding used: [HabitColor]) -> HabitColor {
        let counts = Dictionary(used.map { ($0, 1) }, uniquingKeysWith: +)
        // min(by:) eşitlikte ilk elemanı döndürür; sıra allCases sırası.
        return allCases.min { counts[$0, default: 0] < counts[$1, default: 0] } ?? .purple
    }
}
