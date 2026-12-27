//
//  Typography.swift
//  HabitKit
//

import SwiftUI

extension Font {
    // NEDEN text style tabanlı? Sabit punto Dynamic Type'ı yok sayar; .title gibi bir stil
    // kullanıcının yazı boyutu ayarıyla birlikte büyüyüp küçülür.
    static func display(_ style: Font.TextStyle) -> Font {
        .system(style, weight: .heavy).width(.expanded)
    }
}
