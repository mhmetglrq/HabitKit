//
//  PaywallView.swift
//  HabitKit
//

import StoreKit
import SwiftUI

/// Ücretsiz limit dolunca. Ürünler ve fiyatlar StoreKit'ten (StoreKitProStore).
struct PaywallView: View {
    let habitLimit: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    // Preview'larda yok.
    @Environment(StoreKitProStore.self) private var store: StoreKitProStore?
    @State private var selectedID = StoreKitProStore.yearlyID
    @State private var isPurchasing = false
    @State private var isManagingSubscription = false
    @State private var message: String?

    var body: some View {
        // NEDEN iki düzen? Normal yazı boyutlarında kaydırma yok: ızgara kalan yüksekliğe göre
        // küçülür; başlık, açıklama, planlar ve Continue en küçük iPhone'da da tek bakışta görünür.
        // Çok büyük yazıda metin sığmaz; o zaman içerik kayar.
        Group {
            if dynamicTypeSize > .xLarge {
                ScrollView { pitch(fillsSpace: false) }
                    .scrollBounceBehavior(.basedOnSize)
            } else {
                pitch(fillsSpace: true)
            }
        }
        // Butonlar her yazı boyutunda ekranın altında kalsın; içerik onların üstünde kaysın.
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                // NEDEN altta? Fiyat ve seçenekler kaydırmadan, satın alma butonunun hemen üstünde görünsün.
                products
                    .padding(.bottom, 4)
                Button(action: purchase) {
                    if isPurchasing { ProgressView() } else { Text("Continue") }
                }
                .buttonStyle(.pill(tint: HabitColor.green.field, content: HabitColor.green.ink))
                .disabled(selectedProduct == nil || isPurchasing)

                Button { dismiss() } label: {
                    Text("Not now")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: Metrics.minTapTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)

                footerLinks
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .background(Color.paywallBackground)
        }
        .foregroundStyle(.white)
        .background(Color.paywallBackground.ignoresSafeArea())
        // NEDEN koyu şema? Zemin iki modda da koyu; açık modda durum çubuğu siyah kalsaydı okunmazdı.
        .preferredColorScheme(.dark)
        .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
        .task { if store?.loadState != .loaded { await store?.loadProducts() } }
        // Satın alma, geri yükleme ya da başka cihazdan gelen hak: ekran kapanır.
        .onChange(of: store?.isPro) { _, isPro in
            if isPro == true { dismiss() }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func pitch(fillsSpace: Bool) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            DecorativeGrid()
                .frame(maxWidth: 220, maxHeight: fillsSpace ? .infinity : 160, alignment: .bottomLeading)
                .frame(minHeight: fillsSpace ? 0 : nil)
                .layoutPriority(-1)
                .padding(.top, 16)

            VStack(alignment: .leading, spacing: 10) {
                Text("Your \(spelledLimit) spots are full")
                    .displayFont(.largeTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                // Sadece gerçekten Pro'ya özel olanı vaat ediyoruz; widget ve AI önerileri
                // ücretsiz planda da var.
                Text("The free plan tracks \(spelledLimit) habits. Pro removes the limit, so every new one gets its own color and grid.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                Text("If Pro ends, nothing is deleted. You just can't add more than \(spelledLimit).")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: fillsSpace ? .infinity : nil, alignment: .bottomLeading)
    }

    // MARK: - Ürünler

    private var selectedProduct: Product? {
        store?.products.first { $0.id == selectedID }
    }

    @ViewBuilder
    private var products: some View {
        switch store?.loadState ?? .failed {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 60)
                .accessibilityLabel("Loading Pro options")
        case .failed:
            VStack(alignment: .leading, spacing: 6) {
                Text("Pro options couldn't be loaded. Check your connection and try again.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                Button("Try Again") { Task { await store?.loadProducts() } }
                    .font(.headline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("paywall-unavailable")
        case .loaded:
            VStack(spacing: 8) {
                ForEach(store?.products ?? [], id: \.id) { product in
                    option(product)
                }
            }
        }
    }

    private func option(_ product: Product) -> some View {
        let selected = product.id == selectedID
        return Button { selectedID = product.id } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? HabitColor.green.field : .white.opacity(0.5))
                VStack(alignment: .leading, spacing: 1) {
                    Text(product.displayName)
                        .font(.headline)
                    Text(product.description)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                Text(priceText(product))
                    .font(.headline)
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(selected ? 0.14 : 0.06), in: .rect(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? HabitColor.green.field : .clear, lineWidth: 2)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(product.id)
    }

    /// "$14.99 / year" ya da "$39.99 once"; tutar her zaman StoreKit'ten.
    private func priceText(_ product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return "\(product.displayPrice) once" }
        let unit: String = switch period.unit {
        case .year: "year"
        case .month: "month"
        case .week: "week"
        case .day: "day"
        @unknown default: "period"
        }
        return period.value == 1 ? "\(product.displayPrice) / \(unit)" : "\(product.displayPrice) / \(period.value) \(unit)s"
    }

    private var footerLinks: some View {
        VStack(spacing: 6) {
            HStack(spacing: 16) {
                Button("Restore Purchases", action: restore)
                Button("Manage Subscription") { isManagingSubscription = true }
            }
            HStack(spacing: 16) {
                if let privacy = AppConfig.privacyPolicyURL {
                    Link("Privacy Policy", destination: privacy)
                }
                Link("Terms of Use", destination: AppConfig.termsOfUseURL)
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white.opacity(0.7))
        .buttonStyle(.plain)
        .padding(.bottom, 4)
    }

    // MARK: - Aksiyonlar

    private func purchase() {
        guard let store, let product = selectedProduct else { return }
        isPurchasing = true
        Task {
            defer { isPurchasing = false }
            do {
                if try await store.purchase(product) == .pending {
                    message = "Your purchase is waiting for approval. Pro turns on as soon as it's approved."
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func restore() {
        guard let store else { return }
        Task {
            do {
                try await store.restore()
                if !store.isPro { message = "No Pro purchase was found for this Apple Account." }
            } catch {
                message = error.localizedDescription
            }
        }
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

    // NEDEN oranlar? Kareler verilen alana göre küçülsün; küçük ekranda ızgara başlığa ve
    // planlara yer bırakır. Boşluk ve köşe karenin boyuna oranlı, küçülünce kare gibi kalsın.
    var body: some View {
        let rows = Self.pattern.map { Array($0) }
        GeometryReader { proxy in
            let cell = proxy.size.width / (7 + 6 * 0.25)
            let gap = cell * 0.25
            VStack(spacing: gap) {
                ForEach(rows.indices, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(rows[row].indices, id: \.self) { column in
                            RoundedRectangle(cornerRadius: cell * 0.28, style: .continuous)
                                .fill(color(for: rows[row][column]))
                                .frame(width: cell, height: cell)
                        }
                    }
                }
            }
        }
        .aspectRatio((7 + 6 * 0.25) / (6 + 5 * 0.25), contentMode: .fit)
        .accessibilityHidden(true)
    }
}

#Preview {
    PaywallView(habitLimit: 3)
}
