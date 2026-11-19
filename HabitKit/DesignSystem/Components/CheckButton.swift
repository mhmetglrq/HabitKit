//
//  CheckButton.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
// DesignSystem/Components/CheckButton.swift
import SwiftUI

struct CheckButton: View {
    let isCompleted: Bool
    let color: Color
    // NEDEN `() -> Void`? Buton ne yapacağını bilmiyor; sadece "basıldım" diyor.
    // İşi çağıran tarafa bırakıyoruz. Flutter'daki VoidCallback.
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "checkmark")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(isCompleted ? .white : color)
                .frame(width: 40, height: 40)
                .background(isCompleted ? color : color.opacity(0.15), in: .rect(cornerRadius: 12))
                // NEDEN? isCompleted değişince ikon zıplasın. Flutter'da bunun için
                // AnimationController + Tween yazman gerekirdi.
                .symbolEffect(.bounce, value: isCompleted)
        }
        // NEDEN .plain? Varsayılan buton stili basınca içeriği maviye boyuyor ve soluklaştırıyor.
        // Kendi tasarımımızı kullandığımız için bunu kapatıyoruz.
        .buttonStyle(.plain)
        .animation(.snappy, value: isCompleted)
        // NEDEN koşullu? Sadece "yapılmadı → yapıldı" geçişinde titresin, geri alırken değil.
        // HapticFeedback.lightImpact()'in bildirimsel (declarative) karşılığı.
        .sensoryFeedback(.success, trigger: isCompleted) { old, new in !old && new }
        // NEDEN? VoiceOver sadece "checkmark" demesin, anlamlı bir şey söylesin.
        .accessibilityLabel(isCompleted ? "Completed" : "Mark as done")
    }
}

#Preview {
    // NEDEN @Previewable? Normalde @State sadece View struct'ının içinde kullanılabilir.
    // Bu macro, preview'da da state tutup butonu gerçekten çalışır halde denememizi sağlıyor.
    @Previewable @State var done = false
    CheckButton(isCompleted: done, color: .green) { done.toggle() }
}
