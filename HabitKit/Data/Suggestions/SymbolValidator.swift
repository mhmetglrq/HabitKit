//
//  SymbolValidator.swift
//  HabitKit
//

import Foundation
import UIKit

// LLM var olmayan bir SF Symbol adı uydurabilir; geçersiz ad ekranda boş kare olarak çıkar.
nonisolated struct SymbolValidator: Sendable {
    static let fallbackSymbol = "star.fill"

    // NEDEN closure? Testlerde UIKit'e bağlı kalmadan hangi adların geçerli sayılacağını
    // kontrol edebilmek için.
    let isValid: @Sendable (String) -> Bool

    static let system = SymbolValidator { UIImage(systemName: $0) != nil }

    func resolve(_ name: String?) -> String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty, isValid(trimmed) else { return Self.fallbackSymbol }
        return trimmed
    }
}
