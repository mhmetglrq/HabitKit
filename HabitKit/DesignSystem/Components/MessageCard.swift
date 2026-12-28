//
//  MessageCard.swift
//  HabitKit
//

import SwiftUI

// Boş, hata ve bekleme durumları için ortak kart. Bütün ekranlar aynı dili konuşsun.
struct MessageCard<Actions: View>: View {
    var systemImage: String?
    let title: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.title)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .displayFont(.title3)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(.body)
                    .foregroundStyle(Color.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 10) { actions }
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
    }
}
