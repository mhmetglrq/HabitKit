//
//  DeepLink.swift
//  HabitKit
//

import Foundation

/// Widget'lardan uygulamaya açılan adresler.
nonisolated enum DeepLink: Equatable, Sendable {
    /// Birden fazla alışkanlık gösteren widget'lar ana ekranı açar.
    case home
    /// Boş durumdaki widget'lar formu açar.
    case newHabit
    /// Tek alışkanlık gösteren widget'lar o alışkanlığın detayını açar.
    case habit(UUID)

    static let scheme = "habitkit"

    init?(url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        switch url.host() {
        case "home":
            self = .home
        case "new":
            self = .newHabit
        case "habit":
            guard let raw = url.pathComponents.dropFirst().first, let id = UUID(uuidString: raw) else { return nil }
            self = .habit(id)
        default:
            return nil
        }
    }

    var url: URL {
        switch self {
        case .home: URL(string: "\(Self.scheme)://home")!
        case .newHabit: URL(string: "\(Self.scheme)://new")!
        case .habit(let id): URL(string: "\(Self.scheme)://habit/\(id.uuidString)")!
        }
    }
}
