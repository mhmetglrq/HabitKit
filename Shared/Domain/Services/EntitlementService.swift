//
//  EntitlementService.swift
//  HabitKit
//

import Foundation

// NEDEN protokol? "Kullanıcı Pro mu?" sorusunun tek bir cevabı olmalı. Limit kontrolü de
// liste ekranı da buradan okur; StoreKit bağlandığında sadece implementasyon değişir.
@MainActor
protocol EntitlementService: AnyObject {
    var isPro: Bool { get }
}
