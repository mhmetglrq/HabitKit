//
//  DeepLinkInbox.swift
//  HabitKit
//

import Foundation
import Observation

/// URL dışından gelen yönlendirmeler (bildirime dokunma) için bekleyen deep link.
// NEDEN ayrı kutu? Bildirim uygulamayı soğuk başlatabilir; delege çağrıldığında ana ekran
// henüz kurulmamış olabilir. Ekran açılınca kutudaki link'i alıp boşaltır.
@MainActor
@Observable
final class DeepLinkInbox {
    var pending: DeepLink?
}
