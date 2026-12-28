//
//  Typography.swift
//  HabitKit
//

import SwiftUI

extension Font {
    // NEDEN text style tabanlı? Sabit punto Dynamic Type'ı yok sayar; .title gibi bir stil
    // kullanıcının yazı boyutu ayarıyla birlikte büyüyüp küçülür.
    static func display(_ style: Font.TextStyle, expanded: Bool = true) -> Font {
        .system(style, weight: .heavy).width(expanded ? .expanded : .standard)
    }
}

private struct DisplayFont: ViewModifier {
    let style: Font.TextStyle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // NEDEN erişilebilirlik boyutlarında standart genişlik? Expanded harfler çok geniş;
    // en büyük boyutlarda "vocabulary" gibi tek bir kelime satıra sığmayıp ortadan bölünüyordu.
    func body(content: Content) -> some View {
        content.font(.display(style, expanded: !dynamicTypeSize.isAccessibilitySize))
    }
}

extension View {
    /// Başlık ve sayılar için expanded + heavy yazı; en büyük boyutlarda okunur kalır.
    func displayFont(_ style: Font.TextStyle) -> some View {
        modifier(DisplayFont(style: style))
    }
}
