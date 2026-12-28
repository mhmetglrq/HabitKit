//
//  HabitIcon.swift
//  HabitKit
//

import SwiftUI
import UIKit

// Tasarım ikonları outline çiziyor ama kayıtlı alışkanlıkların çoğunda "book.fill" gibi
// dolu varyantlar var. Veriyi değiştirmek yerine çizerken outline karşılığını seçiyoruz.
struct HabitIcon: View {
    let name: String

    var body: some View {
        Image(systemName: Self.outlineName(for: name))
    }

    static func outlineName(
        for name: String,
        symbolExists: (String) -> Bool = { UIImage(systemName: $0) != nil }
    ) -> String {
        guard name.hasSuffix(".fill") else { return name }
        let base = String(name.dropLast(".fill".count))
        // Bazı sembollerin (ör. "pills.fill" dışında bir şey) outline hali yok; o zaman dolu kalsın.
        return symbolExists(base) ? base : name
    }
}
