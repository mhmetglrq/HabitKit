//
//  ProStoreTests.swift
//  HabitKitTests
//

import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import HabitKit

/// Config/Kilim.storekit; simülatör Mac'in dosyalarını okuyabiliyor.
private let configurationURL = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Config/Kilim.storekit")

@MainActor
@Suite("Pro store", .serialized)
struct ProStoreTests {
    let session: SKTestSession

    init() throws {
        session = try SKTestSession(contentsOf: configurationURL)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
    }

    /// Süre bitimi ve iade StoreKit'e asenkron yansıyor; hak değişene kadar yeniden okunur.
    private func waitForPro(_ expected: Bool, in store: StoreKitProStore) async {
        for _ in 0..<50 where store.isPro != expected {
            try? await Task.sleep(for: .milliseconds(100))
            await store.refreshEntitlements()
        }
    }

    private func loadedStore() async throws -> (StoreKitProStore, yearly: Product, lifetime: Product) {
        let store = StoreKitProStore(defaults: nil)
        await store.loadProducts()
        #expect(store.loadState == .loaded)
        let yearly = try #require(store.products.first { $0.id == StoreKitProStore.yearlyID })
        let lifetime = try #require(store.products.first { $0.id == StoreKitProStore.lifetimeID })
        return (store, yearly, lifetime)
    }

    @Test("Both products load from StoreKit with their price, yearly first")
    func products() async throws {
        let (store, yearly, lifetime) = try await loadedStore()
        #expect(store.products.map(\.id) == [StoreKitProStore.yearlyID, StoreKitProStore.lifetimeID])
        #expect(yearly.subscription?.subscriptionPeriod.unit == .year)
        #expect(lifetime.type == .nonConsumable)
        #expect(!yearly.displayPrice.isEmpty && !lifetime.displayPrice.isEmpty)
    }

    @Test("Buying the yearly plan turns Pro on; when it expires Pro turns off")
    func yearlyThenExpired() async throws {
        let (store, yearly, _) = try await loadedStore()
        #expect(!store.isPro)
        #expect(try await store.purchase(yearly) == .purchased)
        #expect(store.isPro)

        try session.expireSubscription(productIdentifier: StoreKitProStore.yearlyID)
        await waitForPro(false, in: store)
        #expect(!store.isPro)
    }

    @Test("Lifetime stays Pro; a refund takes it away")
    func lifetime() async throws {
        let (store, _, lifetime) = try await loadedStore()
        #expect(try await store.purchase(lifetime) == .purchased)
        #expect(store.isPro)

        let fresh = StoreKitProStore(defaults: nil)
        await fresh.refreshEntitlements()
        #expect(fresh.isPro, "a new launch reads the same entitlement")

        let transaction = try #require(session.allTransactions().first { $0.productIdentifier == StoreKitProStore.lifetimeID })
        try session.refundTransaction(identifier: UInt(transaction.identifier))
        await waitForPro(false, in: store)
        #expect(!store.isPro)
    }

    @Test("Restore reads past purchases")
    func restore() async throws {
        let (store, _, lifetime) = try await loadedStore()
        _ = try await store.purchase(lifetime)
        let reinstalled = StoreKitProStore(defaults: nil)
        try await reinstalled.restore()
        #expect(reinstalled.isPro)
    }
}

@MainActor
@Suite("Pro rules")
struct ProRuleTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Entitlement rule: lifetime, active and expired subscriptions, refunds, other products")
    func entitlementRule() {
        #expect(StoreKitProStore.isEntitled(productID: StoreKitProStore.lifetimeID, expirationDate: nil, revocationDate: nil, now: now))
        #expect(StoreKitProStore.isEntitled(productID: StoreKitProStore.yearlyID, expirationDate: now + 60, revocationDate: nil, now: now))
        #expect(!StoreKitProStore.isEntitled(productID: StoreKitProStore.yearlyID, expirationDate: now - 60, revocationDate: nil, now: now))
        #expect(!StoreKitProStore.isEntitled(productID: StoreKitProStore.lifetimeID, expirationDate: nil, revocationDate: now, now: now))
        #expect(!StoreKitProStore.isEntitled(productID: "other", expirationDate: nil, revocationDate: nil, now: now))
    }

    @Test("When Pro ends nothing is deleted; only adding new habits is limited")
    func lapsedProKeepsData() async throws {
        let habits = (0..<5).map { Habit(name: "Habit \($0)", icon: "star", color: .blue) }
        let repository = FakeHabitRepository(habits: habits)
        let entitlements = FakeEntitlementService(isPro: false)
        let add = AddHabitUseCase(repository: repository, entitlements: entitlements)
        let viewModel = HabitListViewModel(repository: repository, addHabitUseCase: add)
        await viewModel.load()

        #expect(viewModel.habits.count == 5)
        #expect(!viewModel.canAddHabit)
        await viewModel.toggleToday(habits[4])
        #expect(repository.storedHabits[4].isCompleted(on: .now))
        await #expect(throws: HabitLimitError.limitReached) {
            try await add.add(Habit(name: "New", icon: "star", color: .red))
        }
        #expect(repository.storedHabits.count == 5)

        // Düzenleme ve arşivleme de serbest.
        var renamed = habits[0]
        renamed.name = "Renamed"
        try await repository.saveHabit(renamed)
        try await ArchiveHabitUseCase(repository: repository, addHabitUseCase: add).archive(habits[1])
        #expect(repository.storedHabits.map(\.name).contains("Renamed"))
    }
}
