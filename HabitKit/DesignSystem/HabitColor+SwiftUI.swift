//
//  HabitColor+SwiftUI.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
import SwiftUI

// NEDEN burada? Domain'deki anlamı ("yeşil") ekrandaki gerçek renge çeviren köprü.
// Domain SwiftUI'ı bilmiyor, SwiftUI tarafı Domain'i biliyor. Bağımlılık hep içe doğru akar.
extension HabitColor {

    // NEDEN sistem renkleri? Açık/koyu modda ve "Increase Contrast" erişilebilirlik ayarında
    // kendiliğinden doğru tona geçerler. Hex kod yazsaydık bunları elle yönetmemiz gerekirdi.
    //
    // NEDEN `default` yok? Enum'a yeni renk eklenince derleyici burada hata verir ve
    // unutmamızı engeller. `default` olsaydı sessizce yanlış renk gösterirdi.
    //
    // NEDEN `return` yok? Swift 5.9'dan beri switch tek ifade döndürüyorsa return gerekmiyor.
    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .mint: .mint
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        }
    }
}
