//
//  StoreKitProStore.swift
//  HabitKit
//

import Foundation
import Observation
import OSLog
import StoreKit

/// Pro: yıllık abonelik ya da ömür boyu. Ürünler, fiyatlar ve hak StoreKit'ten.
// NEDEN fiyat kodda yok? Ülkeye göre fiyat ve para birimi App Store'dan geliyor; ekrandaki her
// fiyat Product.displayPrice. Yerelde Config/Kilim.storekit kullanılır.
@MainActor
@Observable
final class StoreKitProStore: EntitlementService {
    nonisolated static let yearlyID = "com.nevereverstudio.HabitKit.pro.yearly"
    nonisolated static let lifetimeID = "com.nevereverstudio.HabitKit.pro.lifetime"
    nonisolated static let productIDs = [yearlyID, lifetimeID]

    enum LoadState: Equatable { case idle, loading, loaded, failed }
    enum PurchaseOutcome: Equatable { case purchased, pending, cancelled }

    private(set) var isPro: Bool
    /// Yıllık, sonra ömür boyu.
    private(set) var products: [Product] = []
    private(set) var loadState: LoadState = .idle

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private let now: () -> Date
    private static let cacheKey = "isProCached"
    private static let logger = Logger(subsystem: "com.nevereverstudio.HabitKit", category: "Store")

    /// `defaults`: açılışta StoreKit cevap verene kadar son bilinen durum. nil: önbellek yok (testler).
    init(defaults: UserDefaults? = .standard, now: @escaping () -> Date = { .now }) {
        self.defaults = defaults
        self.now = now
        self.isPro = defaults?.bool(forKey: Self.cacheKey) ?? false
    }

    /// İşlem güncellemelerini dinlemeye başlar ve hakları okur. Uygulama açılışında bir kez.
    func start() {
        guard updates == nil else { return }
        // NEDEN dinleme? Başka cihazda alınan, aile paylaşımı, iade ya da yenileme uygulama
        // açıkken de gelir; bitirilmeyen işlem her açılışta yeniden gelir.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refreshEntitlements()
            }
        }
        Task { await refreshEntitlements() }
    }

    func loadProducts() async {
        guard loadState != .loading else { return }
        loadState = .loading
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = Self.productIDs.compactMap { id in loaded.first { $0.id == id } }
            loadState = products.isEmpty ? .failed : .loaded
        } catch {
            Self.logger.error("Products failed to load: \(error.localizedDescription, privacy: .public)")
            loadState = .failed
        }
    }

    func purchase(_ product: Product) async throws -> PurchaseOutcome {
        switch try await product.purchase() {
        case .success(let result):
            guard case .verified(let transaction) = result else { throw StoreError.unverified }
            await transaction.finish()
            await refreshEntitlements()
            return .purchased
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    /// "Restore Purchases": App Store ile eşitler ve hakları yeniden okur.
    func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if Self.isEntitled(productID: transaction.productID, expirationDate: transaction.expirationDate,
                               revocationDate: transaction.revocationDate, now: now()) {
                entitled = true
            }
        }
        isPro = entitled
        defaults?.set(entitled, forKey: Self.cacheKey)
    }

    /// Bir işlem Pro verir mi. Saf kural; abonelik bitince false olur, veri tarafında hiçbir şey değişmez.
    nonisolated static func isEntitled(productID: String, expirationDate: Date?, revocationDate: Date?, now: Date) -> Bool {
        guard productIDs.contains(productID), revocationDate == nil else { return false }
        if let expirationDate { return expirationDate > now }
        return true
    }
}

nonisolated enum StoreError: LocalizedError {
    case unverified

    var errorDescription: String? {
        switch self {
        case .unverified: "The App Store couldn't verify this purchase."
        }
    }
}
