//
//  HexColorMapper.swift
//  HabitKit
//

import Foundation

// LLM herhangi bir hex renk üretebilir ama uygulama sadece HabitColor paletini tanıyor.
nonisolated enum HexColorMapper {
    static let fallback: HabitColor = .blue

    // Her rengin doygun "ton çapası" (iOS sistem renkleri). NEDEN ekrandaki pastel alan renkleri
    // değil? LLM doygun renkler üretiyor; pastellere uzaklık ölçünce koyu mor ve indigo
    // kırmızıya düşüyordu. Ton niyetini doygun çapalar daha iyi yakalıyor.
    private static let reference: [(color: HabitColor, rgb: RGB)] = [
        (.red, RGB(255, 59, 48)),
        (.orange, RGB(255, 149, 0)),
        (.yellow, RGB(255, 204, 0)),
        (.green, RGB(52, 199, 89)),
        (.mint, RGB(0, 199, 190)),
        (.blue, RGB(0, 122, 255)),
        (.indigo, RGB(88, 86, 214)),
        (.purple, RGB(175, 82, 222)),
        (.pink, RGB(255, 45, 85))
    ]

    static func nearestColor(to hex: String?) -> HabitColor {
        guard let hex, let rgb = RGB(hex: hex) else { return fallback }
        return reference.min { rgb.distance(to: $0.rgb) < rgb.distance(to: $1.rgb) }?.color ?? fallback
    }

    struct RGB {
        let r: Double, g: Double, b: Double

        init(_ r: Double, _ g: Double, _ b: Double) {
            self.r = r; self.g = g; self.b = b
        }

        init?(hex: String) {
            var string = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            if string.hasPrefix("#") { string.removeFirst() }
            guard string.count == 6, let value = UInt32(string, radix: 16) else { return nil }
            self.init(
                Double((value >> 16) & 0xFF),
                Double((value >> 8) & 0xFF),
                Double(value & 0xFF)
            )
        }

        // NEDEN düz Öklid değil? "Redmean" formülü insan gözünün renk farkı algısına
        // daha yakın; örneğin koyu morları maviye değil indigo/mora eşliyor.
        func distance(to other: RGB) -> Double {
            let meanR = (r + other.r) / 2
            let dr = r - other.r, dg = g - other.g, db = b - other.b
            return (2 + meanR / 256) * dr * dr + 4 * dg * dg + (2 + (255 - meanR) / 256) * db * db
        }
    }
}
