//
//  InstallID.swift
//  HabitKit
//

import Foundation

/// AI isteklerinde gönderilen rastgele kurulum kimliği. Kişisel veri içermez.
// NEDEN UserDefaults? JSON yedeği sadece SwiftData'daki alışkanlık, gün ve kilimleri yazar;
// kimlik yedeğe girmez, başka bir cihaza taşınmaz. Hiçbir yerde loglanmaz.
nonisolated enum InstallID {
    static let defaultsKey = "aiInstallID"

    static func current(in defaults: UserDefaults = .standard) -> String {
        if let stored = defaults.string(forKey: defaultsKey), UUID(uuidString: stored) != nil {
            return stored
        }
        let id = UUID().uuidString
        defaults.set(id, forKey: defaultsKey)
        return id
    }
}
