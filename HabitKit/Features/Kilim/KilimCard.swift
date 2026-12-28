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
    /// Hafta bitince birkaç saniye başlık "Kilim complete!", metin sarı.
    @State private var weekHighlight: KilimCelebration?

    private var title: String {
        weekHighlight != nil ? "Kilim complete!" : "\(done) of \(expected) woven"
    }

    var body: some View {
        // NEDEN AnyLayout? En büyük yazı boyutlarında metin kilimin yanına sığmıyor; altına geçiyor.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 16))

        // Kilimin üstünü hiçbir şey örtmez; kutlama karelerde ışık dalgası ve metinde.
        layout {
            KilimGrid(week: week, unwovenOpacity: 0.2, celebration: celebration)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 190)
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .displayFont(.title2)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                Spacer(minLength: 0)
                Text(message)
                    .font(.subheadline.weight(weekHighlight != nil ? .semibold : .regular))
                    .foregroundStyle(weekHighlight != nil ? HabitColor.yellow.field : .white.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.summarySurface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        // Reduce Motion'da metin geçişsiz değişir.
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: message)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: weekHighlight)
        // Hafif haptik her dokunuşta; satır bitince orta, hafta bitince belirgin (güçlü vuruş ve başarı).
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: weaveFeedback)
        .sensoryFeedback(trigger: celebration) { _, new in
            switch new?.kind {
            case .week: .impact(weight: .heavy, intensity: 1)
            case .row: .impact(weight: .medium)
            case nil: nil
            }
        }
        .sensoryFeedback(trigger: celebration) { _, new in
            new?.kind == .week ? .success : nil
        }
        .onChange(of: celebration) { _, new in
            guard let new else { return }
            announce(new)
            guard new.kind == .week else { return }
            weekHighlight = new
            Task {
                try? await Task.sleep(for: .seconds(3))
                // Bu arada yeni bir kutlama geldiyse onu kapatma.
                guard weekHighlight?.id == new.id else { return }
                weekHighlight = nil
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week's kilim, \(week.pattern.name)")
        .accessibilityValue("\(done) of \(expected) woven today. \(week.wovenCount) of \(KilimWeek.cellCount) squares. \(message)")
        .accessibilityHint("Shows your kilims")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("KilimCard")
    }

    private func announce(_ celebration: KilimCelebration) {
        let text = celebration.kind == .week ? "Kilim complete! \(message)" : message
        var announcement = AttributedString(text)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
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
