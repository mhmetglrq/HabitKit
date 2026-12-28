//
//  PillButtonStyle.swift
//  HabitKit
//

import SwiftUI

// Tasarımdaki bütün metin butonları: 15 köşe, en az 50 pt yükseklik, dolu ya da çerçeveli.
struct PillButtonStyle: ButtonStyle {
    enum Kind { case filled, outlined }

    var kind: Kind = .filled
    var tint: Color = .primary
    var content: Color = Color(.systemBackground)
    /// Pasifken soluklaşsın mı. "Yakında" gibi bilgi veren pasif butonlar okunur kalmalı.
    var dimsWhenDisabled = true

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(kind == .filled ? content : tint)
            .background {
                switch kind {
                case .filled: shape.fill(tint)
                case .outlined: shape.strokeBorder(tint, lineWidth: 2)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : (dimsWhenDisabled ? 0.45 : 0.9))
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static func pill(_ kind: PillButtonStyle.Kind = .filled, tint: Color = .primary, content: Color = Color(.systemBackground), dimsWhenDisabled: Bool = true) -> PillButtonStyle {
        PillButtonStyle(kind: kind, tint: tint, content: content, dimsWhenDisabled: dimsWhenDisabled)
    }
}

// Başlıktaki kare ikon butonları (AI, +, takvim okları).
struct SquareIconButtonStyle: ButtonStyle {
    var background: Color
    var foreground: Color
    var size: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(background, in: .rect(cornerRadius: Radius.button, style: .continuous))
            .contentShape(.rect(cornerRadius: Radius.button))
            .opacity(configuration.isPressed ? 0.7 : 1)
            // NEDEN sınır? İkon kutunun içinde kalmalı; dokunma alanı zaten 48 pt,
            // metin olmadığı için en büyük boyutlarda büyütmek okunurluğa bir şey katmıyor.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
