//
//  KilimCard.swift
//  HabitKit
//

import SwiftUI

/// Today ekranındaki bu haftanın kilimi.
struct KilimCard: View {
    let week: KilimWeek
    let done: Int
    let expected: Int
    let message: String
    let celebration: KilimCelebration?
    let weaveFeedback: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var banner: KilimCelebration?

    var body: some View {
        // NEDEN AnyLayout? En büyük yazı boyutlarında metin kilimin yanına sığmıyor; altına geçiyor.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 16))

        layout {
            KilimGrid(week: week, unwovenOpacity: 0.2, celebration: celebration)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 190)
            VStack(alignment: .leading, spacing: 10) {
                Text("\(done) of \(expected) woven")
                    .displayFont(.title2)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.summarySurface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .overlay(alignment: .bottom) {
            if let banner {
                CelebrationBanner(kind: banner.kind)
                    .padding(12)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: message)
        // Hafif haptik her dokunuşta; satır bitince orta, hafta bitince başarı.
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: weaveFeedback)
        .sensoryFeedback(trigger: celebration) { _, new in
            switch new?.kind {
            case .week: .success
            case .row: .impact(weight: .medium)
            case nil: nil
            }
        }
        .onChange(of: celebration) { _, new in
            guard let new else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.35)) { banner = new }
            Task {
                try? await Task.sleep(for: .seconds(new.kind == .week ? 3 : 1.6))
                // Bu arada yeni bir kutlama geldiyse onu kapatma.
                guard banner?.id == new.id else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { banner = nil }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week's kilim, \(week.pattern.name)")
        .accessibilityValue("\(done) of \(expected) woven today. \(week.wovenCount) of \(KilimWeek.cellCount) squares. \(message)")
        .accessibilityHint("Shows your kilims")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("KilimCard")
    }
}

/// Satır için küçük, hafta için belirgin kutlama.
private struct CelebrationBanner: View {
    let kind: KilimCelebration.Kind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: kind == .week ? "sparkles" : "checkmark.circle.fill")
                .symbolEffect(.bounce, options: .nonRepeating, isActive: !reduceMotion)
            Text(kind == .week ? "Kilim complete!" : "Row woven")
        }
        .font(kind == .week ? .headline : .subheadline.weight(.semibold))
        .foregroundStyle(Color.summarySurface)
        .padding(.horizontal, kind == .week ? 18 : 12)
        .padding(.vertical, kind == .week ? 12 : 7)
        .background(kind == .week ? HabitColor.yellow.field : Color.white, in: .capsule)
        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        .accessibilityIdentifier(kind == .week ? "kilim-week-celebration" : "kilim-row-celebration")
    }
}

#if DEBUG
#Preview {
    let habits = Habit.previewList
    let today = CalendarDay.today()
    let week = KilimWeaver.week(starting: KilimWeaver.weekStart(containing: today, firstWeekday: 2),
                                habits: habits, today: today, firstWeekday: 2)
    KilimCard(week: week, done: 2, expected: 3, message: "Finish 1 more to complete Thursday's row.",
              celebration: nil, weaveFeedback: 0)
        .padding()
        .background(Color.appBackground)
}
#endif
