//
//  Tokens.swift
//  HabitKit
//

import SwiftUI
import UIKit

// NEDEN burada? Domain'deki anlamı ("yeşil") ekrandaki gerçek renge çeviren köprü.
// Domain SwiftUI'ı bilmiyor, SwiftUI tarafı Domain'i biliyor. Bağımlılık hep içe doğru akar.
extension HabitColor {
    // NEDEN iki ton? Kart zemini (alan) açık ve canlı; üstündeki yazı, ikon ve dolu hücreler
    // (mürekkep) aynı rengin çok koyu hali. Kontrast iki modda da aynı kalsın diye
    // bu renkler açık/koyu moda göre değişmiyor.
    //
    // NEDEN `default` yok? Enum'a yeni renk eklenince derleyici burada hata verir.
    var field: Color {
        switch self {
        case .red: Color(hex: 0xFF8A80)
        case .orange: Color(hex: 0xFFB45A)
        case .yellow: Color(hex: 0xFFE066)
        case .green: Color(hex: 0xB5EC6A)
        case .mint: Color(hex: 0x7FE8CB)
        case .blue: Color(hex: 0x8DC9FF)
        case .indigo: Color(hex: 0xAAB2FF)
        case .purple: Color(hex: 0xD3A6FF)
        case .pink: Color(hex: 0xFFA3D1)
        }
    }

    var ink: Color {
        switch self {
        case .red: Color(hex: 0x450A05)
        case .orange: Color(hex: 0x3E1D00)
        case .yellow: Color(hex: 0x3A2C00)
        case .green: Color(hex: 0x17330A)
        case .mint: Color(hex: 0x04352A)
        case .blue: Color(hex: 0x062849)
        case .indigo: Color(hex: 0x151A52)
        case .purple: Color(hex: 0x2F0E50)
        case .pink: Color(hex: 0x4A0A2C)
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// Açık ve koyu modda farklı olan yüzeyler için.
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }

    static var appBackground: Color { .dynamic(light: 0xECEEF2, dark: 0x0B0C0F) }
    /// Haftalık özet kartı; açık modda da koyu kalır.
    static var summarySurface: Color { .dynamic(light: 0x15171C, dark: 0x1A1C22) }
    /// Özetteki ve paywall grid'indeki boş dilim.
    static var summaryEmpty: Color { Color(hex: 0x2A2D36) }
    /// Ana zemin üzerindeki açık kartlar ve ikincil butonlar.
    static var surface: Color { .dynamic(light: 0xFFFFFF, dark: 0x1A1C22) }
    /// Ana zemin ve açık kartlar üzerindeki ikincil metin. Sistem .secondary'si bu zeminlerde
    /// yeterince kontrast vermiyordu.
    static var secondaryText: Color { .dynamic(light: 0x565C68, dark: 0xA5AAB5) }
}

enum Radius {
    static let card: CGFloat = 24
    static let button: CGFloat = 15
}

enum Metrics {
    // Apple HIG'in en küçük dokunma alanı.
    static let minTapTarget: CGFloat = 44
    /// Boş hücre ve dilimlerde mürekkebin opaklığı.
    static let emptyOpacity: Double = 0.14
}
