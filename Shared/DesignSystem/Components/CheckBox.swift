//
//  CheckBox.swift
//  HabitKit
//

import SwiftUI

/// Kontrol butonunun görünümü; uygulamadaki CheckButton ve widget butonları paylaşır.
/// Yapıldıysa mürekkep dolu ve tikli, yapılmadıysa tiksiz boş çerçeve.
struct CheckBox: View {
    let isCompleted: Bool
    let ink: Color
    let field: Color
    var size: CGFloat = 48
    /// Widget'ın tinted/clear görünümü: renkler kaybolur, tik dolgudan oyularak çizilir.
    var isAccented = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.31, style: .continuous)
        let tick = Image(systemName: "checkmark")
            .font(.system(size: size * 0.38, weight: .bold))

        Group {
            if isCompleted {
                if isAccented {
                    // NEDEN oyma? Tinted görünümde her şey tek renge döner; alan renginde çizilen
                    // tik dolgunun içinde kaybolurdu. Oyulan tik her renkte görünür kalır.
                    ZStack {
                        shape.fill(ink)
                        tick.blendMode(.destinationOut)
                    }
                    .compositingGroup()
                } else {
                    ZStack {
                        shape.fill(ink)
                        tick.foregroundStyle(field)
                    }
                }
            } else {
                shape.strokeBorder(ink, lineWidth: max(2, size * 0.052))
            }
        }
        .frame(width: size, height: size)
        .contentShape(shape)
    }
}
