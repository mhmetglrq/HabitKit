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

    // Sadece gerçekten Pro'ya özel olanı vaat ediyoruz; ücretsiz planda da olan şeyleri
    // (AI önerileri, geçmiş) avantaj gibi göstermek yanıltıcı olurdu.
    private let benefits: [(icon: String, text: String)] = [
        ("infinity", "Unlimited habits"),
        ("gift.fill", "Every future Pro feature"),
        ("heart.fill", "Support an indie developer")
    ]

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            Image(systemName: "crown.fill")
                .font(.system(size: 56))
                .foregroundStyle(.yellow.gradient)

            VStack(spacing: 8) {
                Text("Upgrade to Pro")
                    .font(.largeTitle.bold())
                Text("The free plan includes up to \(habitLimit) habits.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 16) {
                ForEach(benefits, id: \.text) { benefit in
                    HStack(spacing: 14) {
                        // Sabit genişlik: ikonlar farklı genişlikte olsa da metinler hizalı başlasın.
                        Image(systemName: benefit.icon)
                            .foregroundStyle(.tint)
                            .frame(width: 28)
                        Text(benefit.text)
                    }
                    .font(.body.weight(.medium))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))

            Spacer()

            VStack(spacing: 12) {
                // StoreKit henüz bağlı değil; buton görünür ama bilerek pasif.
                Button {} label: {
                    Text("Upgrade (coming soon)")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(true)

                Button("Not now") { dismiss() }
            }
        }
        .padding(24)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    PaywallView(habitLimit: 3)
}
