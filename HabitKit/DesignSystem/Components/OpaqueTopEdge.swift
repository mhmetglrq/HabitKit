//
//  OpaqueTopEdge.swift
//  HabitKit
//

import SwiftUI

extension View {
    /// Durum çubuğunun arkasını ekranın zemin rengiyle doldurur; kaydırılan içerik orada
    /// görünmez. NEDEN? Saydam üst alanda kartlar saatin ve pilin arkasından geçip okunurluğu
    /// bozuyordu; iOS 26'nın bulanık kenar efekti de tasarımdaki düz zeminle uyuşmuyor.
    func opaqueTopEdge(_ color: Color) -> some View {
        self
            .scrollEdgeEffectHidden(true, for: .top)
            .overlay(alignment: .top) {
                // Güvenli alanın üst boşluğu kadar bir şerit, içeriğin hemen üstüne kaydırılıyor.
                // NEDEN ölçerek? ignoresSafeArea'lı sıfır yükseklikli şerit gizli navigation
                // bar'lı ekranda durum çubuğuna kadar uzanmıyordu.
                GeometryReader { proxy in
                    color
                        .frame(height: proxy.safeAreaInsets.top)
                        .offset(y: -proxy.safeAreaInsets.top)
                }
                .allowsHitTesting(false)
            }
    }
}
