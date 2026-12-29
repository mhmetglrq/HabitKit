//
//  HabitCardLayout.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import SwiftUI

/// Alışkanlık kartının düzeni: ikon, isim, seri, kontrol butonu ve altta grid.
// NEDEN buton ve grid dışarıdan? Uygulama kartı butonda closure çalıştırıyor, widget ise
// App Intent; grid'in hafta sayısını da widget kendi boyutuna göre seçiyor. Geri kalan
// düzen tek yerde kalsın ki kart ve widget birbirinden kopmasın.
struct HabitCardLayout<Check: View, Grid: View>: View {
    let habit: Habit
    var today: Date = .now
    var spacing: CGFloat = 16
    /// nil: isim gerektiği kadar satıra yayılır (uygulama). Widget'ta sabit yükseklik var;
    /// uzun isim grid'i ezmesin diye satır sınırlanır ve sondan kısalır.
    var titleLineLimit: Int? = nil
    @ViewBuilder let check: Check
    @ViewBuilder let grid: Grid

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if dynamicTypeSize.isAccessibilitySize {
                // En büyük boyutlarda isim yan yana sıkışınca harf harf kırpılıyordu;
                // ikon ve buton üst satıra çıkıyor, isim tam genişliği alıyor.
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center) {
                        icon
                        Spacer()
                        check
                    }
                    titles
                }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    icon.padding(.top, 4)
                    titles.frame(maxWidth: .infinity, alignment: .leading)
                    check
                }
            }

            grid
        }
    }

    private var icon: some View {
        HabitIcon(name: habit.icon)
            .font(.title2)
            .frame(minWidth: 32)
            .accessibilityHidden(true)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 2) {
            title
            Text(Self.streakText(for: habit, today: today))
                .font(.subheadline.weight(.medium))
        }
    }

    @ViewBuilder
    private var title: some View {
        if titleLineLimit != nil {
            // Widget'ta satır sınırlı: önce expanded, sığmazsa aynı kalınlıkta normal genişlik,
            // o da sığmazsa sondan kısalır.
            ViewThatFits(in: .horizontal) {
                titleText(width: .expanded).fixedSize(horizontal: true, vertical: false)
                titleText(width: .standard)
            }
        } else {
            Text(habit.name)
                .displayFont(.title3)
                // NEDEN ayrıca? Widget'ta fonttaki kalınlık tek başına uygulanmıyor, başlık ince çıkıyordu.
                .fontWeight(.heavy)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func titleText(width: Font.Width) -> some View {
        Text(habit.name)
            .font(.system(.title3, weight: .heavy).width(width))
            .fontWeight(.heavy)
            .lineLimit(titleLineLimit)
            .truncationMode(.tail)
    }

    static func streakText(for habit: Habit, today: Date) -> String {
        StreakLabels.cardLine(for: habit, today: today)
    }
}
