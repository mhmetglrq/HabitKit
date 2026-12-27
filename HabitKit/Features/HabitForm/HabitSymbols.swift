//
//  HabitSymbols.swift
//  HabitKit
//

import Foundation

// NEDEN sabit bir liste? Binlerce SF Symbol arasında arama yaptırmak MVP için fazla;
// alışkanlıklara uyan, hepsi iOS 17+'da bulunan semboller seçildi.
enum HabitSymbols {
    static let all: [String] = [
        "star.fill", "flame.fill", "sparkles", "checkmark.seal.fill",
        "figure.run", "figure.walk", "figure.yoga", "figure.strengthtraining.traditional",
        "bicycle", "dumbbell.fill", "heart.fill", "figure.mind.and.body",
        "drop.fill", "cup.and.saucer.fill", "fork.knife", "carrot.fill",
        "leaf.fill", "pills.fill", "bed.double.fill", "moon.fill",
        "sun.max.fill", "brain.head.profile", "book.fill", "books.vertical.fill",
        "pencil", "graduationcap.fill", "lightbulb.fill", "character.book.closed.fill",
        "music.note", "guitars.fill", "paintbrush.fill", "camera.fill",
        "laptopcomputer", "keyboard", "globe", "banknote.fill",
        "cart.fill", "house.fill", "tree.fill", "pawprint.fill",
        "person.2.fill", "phone.down.fill", "nosign", "timer"
    ]
}
