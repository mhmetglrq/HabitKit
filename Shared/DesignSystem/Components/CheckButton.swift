//
//  CheckButton.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import SwiftUI

struct CheckButton: View {
    let isCompleted: Bool
    /// Mürekkep rengi: yapıldıysa dolgu, yapılmadıysa çerçeve.
    let ink: Color
    /// Kartın alan rengi: dolu butonun içindeki tik bu renkte.
    let field: Color
    var size: CGFloat = 48
    // NEDEN `() -> Void`? Buton ne yapacağını bilmiyor; sadece "basıldım" diyor.
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            let shape = RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
            // Yapılmadıysa tik yok, sadece boş çerçeve: tik "yapıldı" anlamına geliyor;
            // çerçeveli tik kullanıcıya zaten işaretlenmiş gibi görünüyordu.
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(field)
                .opacity(isCompleted ? 1 : 0)
                .frame(width: size, height: size)
                .background {
                    if isCompleted {
                        shape.fill(ink)
                    } else {
                        shape.strokeBorder(ink, lineWidth: 2.5)
                    }
                }
                .contentShape(shape)
                .symbolEffect(.bounce, value: isCompleted)
        }
        // NEDEN .plain? Varsayılan stil basınca içeriği soluklaştırıp mavi tonluyor.
        .buttonStyle(.plain)
        .animation(.snappy, value: isCompleted)
        // Sadece "yapılmadı → yapıldı" geçişinde titresin, geri alırken değil.
        .sensoryFeedback(.success, trigger: isCompleted) { old, new in !old && new }
        .accessibilityLabel(isCompleted ? "Completed" : "Mark as done")
    }
}

#Preview {
    @Previewable @State var done = false
    CheckButton(isCompleted: done, ink: HabitColor.green.ink, field: HabitColor.green.field) { done.toggle() }
        .padding()
        .background(HabitColor.green.field)
}
