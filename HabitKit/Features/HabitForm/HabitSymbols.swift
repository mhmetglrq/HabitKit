//
//  HabitSymbols.swift
//  HabitKit
//

import Foundation

// NEDEN sabit bir liste? Binlerce SF Symbol arasında arama yaptırmak MVP için fazla;
// alışkanlıklara uyan semboller seçildi.
enum HabitSymbols {
    /// Tasarımdaki 12 ikon; formda her zaman görünür.
    static let featured: [String] = [
        "figure.run", "book.fill", "drop.fill", "dumbbell.fill", "moon.fill", "leaf.fill",
        "pencil", "cup.and.saucer.fill", "music.note", "heart.fill", "bolt.fill", "sun.max.fill"
    ]

    /// "More icons" ile açılanlar.
    static let more: [String] = [
        "star.fill", "flame.fill", "sparkles", "checkmark.seal.fill",
        "figure.walk", "figure.yoga", "figure.strengthtraining.traditional", "bicycle",
        "figure.mind.and.body", "fork.knife", "carrot.fill", "pills.fill",
        "bed.double.fill", "brain.head.profile", "books.vertical.fill", "graduationcap.fill",
        "lightbulb.fill", "character.book.closed.fill", "guitars.fill", "paintbrush.fill",
        "camera.fill", "laptopcomputer", "keyboard", "globe",
        "banknote.fill", "cart.fill", "house.fill", "tree.fill",
        "pawprint.fill", "person.2.fill", "phone.down.fill", "nosign", "timer"
    ]

    static let all: [String] = featured + more
}
