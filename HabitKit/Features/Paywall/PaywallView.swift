//
//  PaywallView.swift
//  HabitKit
//

import SwiftUI

// NEDEN ViewModel yok? Ekran şimdilik statik; StoreKit bağlandığında ürün yükleme ve
// satın alma durumu için bir ViewModel eklenecek.
struct PaywallView: View {
    let habitLimit: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                DecorativeGrid()
                    .padding(.top, 24)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Your \(spelledLimit) spots are full")
                        .displayFont(.largeTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    // Sadece gerçekten Pro'ya özel olanı vaat ediyoruz; widget ve AI önerileri
                    // ücretsiz planda da var.
                    Text("The free plan tracks \(spelledLimit) habits. Pro removes the limit, so every new one gets its own color and grid.")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Butonlar her yazı boyutunda ekranın altında kalsın; içerik onların üstünde kaysın.
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                // StoreKit henüz bağlı değil: fiyat yazmıyoruz, buton görünür ama bilerek pasif.
                Button("Pro is coming soon") {}
                    .buttonStyle(.pill(tint: HabitColor.green.field, content: HabitColor.green.ink, dimsWhenDisabled: false))
                    .disabled(true)

                Button { dismiss() } label: {
                    Text("Not now")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: Metrics.minTapTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .background(Color.paywallBackground)
        }
        .foregroundStyle(.white)
        .background(Color.paywallBackground.ignoresSafeArea())
        // NEDEN koyu şema? Zemin iki modda da koyu; açık modda durum çubuğu siyah kalsaydı okunmazdı.
        .preferredColorScheme(.dark)
    }

    private var spelledLimit: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        // Arayüz İngilizce; bölge ayarı ne olursa olsun "three" yazsın.
        formatter.locale = Locale(identifier: "en")
        return formatter.string(from: habitLimit as NSNumber) ?? "\(habitLimit)"
    }
}

private extension Color {
    static var paywallBackground: Color { Color(hex: 0x15171C) }
}

// Tasarımdaki renkli 7×6 desen: dolmuş bir haftanın görüntüsü. Sadece süs.
private struct DecorativeGrid: View {
    private static let pattern: [String] = [
        "......P",
        "...MB.P",
        "GR.MB.P",
        "GROM.K.",
        "GROMBK.",
        "GROMBK."
    ]

    private func color(for code: Character) -> Color {
        switch code {
        case "G": HabitColor.green.field
        case "R": HabitColor.red.field
        case "O": HabitColor.orange.field
        case "M": HabitColor.mint.field
        case "B": HabitColor.blue.field
        case "K": HabitColor.pink.field
        case "P": HabitColor.purple.field
        default: Color.summaryEmpty
        }
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 7), spacing: 10) {
            // NEDEN offset? Aynı satır deseni iki kez geçiyor; satırın kendisi kimlik olamaz.
            ForEach(Array(Self.pattern.joined().enumerated()), id: \.offset) { _, code in
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .fill(color(for: code))
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    PaywallView(habitLimit: 3)
}
