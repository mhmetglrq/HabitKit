//
//  HabitFormView.swift
//  HabitKit
//

import SwiftUI
import UIKit

struct HabitFormView: View {
    @State private var viewModel: HabitFormViewModel
    @State private var isShowingPaywall = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 64

    init(viewModel: HabitFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        let field = viewModel.color.field
        let ink = viewModel.color.ink

        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                VStack(alignment: .leading, spacing: 20) {
                    HabitIcon(name: viewModel.icon)
                        .font(.system(size: iconSize, weight: .regular))
                        .frame(height: iconSize * 1.1)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)

                    UnderlinedField(label: "Name", prompt: "Habit name", text: $viewModel.name, ink: ink, isTitle: true)
                    UnderlinedField(label: "Description, optional", prompt: "When, where or how much", text: $viewModel.details, ink: ink, isTitle: false)

                    if let message = viewModel.errorMessage {
                        Label(message, systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                }

                goalSection(ink: ink, field: field)
                reminderSection(ink: ink, field: field)
                iconSection(ink: ink, field: field)
                colorSection(ink: ink)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.immediately)
        // NEDEN kaydırmanın dışında? Cancel/Save her an erişilebilir kalsın; zemini opak,
        // içerik altından geçerken görünmüyor.
        .safeAreaInset(edge: .top, spacing: 0) {
            topBar(ink: ink, field: field)
                .foregroundStyle(ink)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
                .background(field)
        }
        .opaqueTopEdge(field)
        .background(field.ignoresSafeArea())
        .animation(.snappy, value: viewModel.color)
        .animation(.snappy, value: viewModel.showsAllIcons)
        .tint(ink)
        // NEDEN açık şema? Alan renkleri iki modda da açık; koyu modda durum çubuğu ve
        // klavye/imleç gibi sistem öğeleri renkli zeminde okunmaz kalırdı.
        .preferredColorScheme(.light)
        // Liste eski olabilir (ör. başka bir yerden eklenmiş alışkanlık); limit
        // kaydetme anında aşılırsa da kullanıcı sebebini paywall'da görsün.
        .onChange(of: viewModel.limitReached) { _, reached in
            if reached { isShowingPaywall = true }
        }
        // Paywall tam ekran: koyu zemin durum çubuğunun arkasına kadar uzansın.
        .fullScreenCover(isPresented: $isShowingPaywall) {
            PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
        }
        .alert("Notifications are off", isPresented: $viewModel.showsNotificationsOffAlert) {
            Button("Open Settings") { openNotificationSettings() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("Turn on notifications for HabitKit in Settings to get reminders.")
        }
        .animation(.snappy, value: viewModel.isReminderOn)
        .animation(.snappy, value: viewModel.isWeekly)
        .animation(.snappy, value: viewModel.showsGoalChangeNote)
        .animation(.snappy, value: viewModel.showsReminderWarning)
        // İzin Ayarlar'dan değişmiş olabilir: form açılınca ve uygulamaya dönünce yeniden bak.
        .task { await viewModel.refreshNotificationStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await viewModel.refreshNotificationStatus() } }
        }
    }

    private func openNotificationSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
    }

    private var reminderToggle: Binding<Bool> {
        Binding(
            get: { viewModel.isReminderOn },
            set: { newValue in Task { await viewModel.setReminderEnabled(newValue) } }
        )
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: viewModel.reminderHour, minute: viewModel.reminderMinute, second: 0, of: .now) ?? .now
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                viewModel.reminderHour = components.hour ?? 9
                viewModel.reminderMinute = components.minute ?? 0
            }
        )
    }

    private func goalSection(ink: Color, field: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Goal")
                .displayFont(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 6) {
                    goalChip("Every day", isSelected: !viewModel.isWeekly, ink: ink, field: field) { viewModel.isWeekly = false }
                    goalChip("Weekly", isSelected: viewModel.isWeekly, ink: ink, field: field) { viewModel.isWeekly = true }
                }

                if viewModel.isWeekly {
                    HStack(spacing: 12) {
                        Text(viewModel.timesPerWeekText)
                            .font(.headline)
                            .contentTransition(.numericText())
                            .frame(maxWidth: .infinity, alignment: .leading)
                        stepButton("minus", label: "Fewer days", enabled: viewModel.canDecreaseTimesPerWeek, ink: ink) {
                            viewModel.decreaseTimesPerWeek()
                        }
                        stepButton("plus", label: "More days", enabled: viewModel.canIncreaseTimesPerWeek, ink: ink) {
                            viewModel.increaseTimesPerWeek()
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Times a week")
                    .accessibilityValue("\(viewModel.timesPerWeek)")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: viewModel.increaseTimesPerWeek()
                        case .decrement: viewModel.decreaseTimesPerWeek()
                        @unknown default: break
                        }
                    }
                }

                if viewModel.showsGoalChangeNote {
                    Label("Changing the goal recalculates your streak.", systemImage: "info.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("goal-change-note")
                }
            }
            .padding(16)
            .background(ink.opacity(0.1), in: .rect(cornerRadius: Radius.card, style: .continuous))
        }
    }

    private func goalChip(_ title: String, isSelected: Bool, ink: Color, field: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isSelected ? field : ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.minTapTarget)
                .background(isSelected ? ink : ink.opacity(0.1), in: .rect(cornerRadius: Radius.button, style: .continuous))
                .contentShape(.rect(cornerRadius: Radius.button))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func stepButton(_ symbol: String, label: String, enabled: Bool, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.headline.weight(.bold))
                .frame(width: Metrics.minTapTarget, height: Metrics.minTapTarget)
                .background(ink.opacity(0.1), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private func reminderSection(ink: Color, field: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Reminder")
                .displayFont(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 16) {
                Toggle("Remind me", isOn: reminderToggle)
                    .font(.headline)
                    .disabled(viewModel.isRequestingPermission)

                if viewModel.isReminderOn {
                    DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                        .font(.headline)

                    HStack(spacing: 6) {
                        ForEach(viewModel.weekdayOrder, id: \.self) { weekday in
                            let isSelected = viewModel.reminderWeekdays.contains(weekday)
                            Button {
                                viewModel.toggleWeekday(weekday)
                            } label: {
                                Text(viewModel.weekdayLetter(weekday))
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(isSelected ? field : ink)
                                    .frame(maxWidth: .infinity, minHeight: Metrics.minTapTarget)
                                    .background(isSelected ? ink : ink.opacity(0.1), in: .rect(cornerRadius: Radius.button, style: .continuous))
                                    .contentShape(.rect(cornerRadius: Radius.button))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(viewModel.weekdayName(weekday))
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

                    Text(viewModel.reminderDaysSummary)
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.7)
                }

                if viewModel.showsReminderWarning {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Notifications are off in Settings, so this reminder won't arrive.", systemImage: "bell.slash.fill")
                            .font(.subheadline.weight(.semibold))
                        Button("Open Settings") { openNotificationSettings() }
                            .buttonStyle(.pill(.outlined, tint: ink))
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("reminder-warning")
                }
            }
            .padding(16)
            .background(ink.opacity(0.1), in: .rect(cornerRadius: Radius.card, style: .continuous))
        }
    }

    private func topBar(ink: Color, field: Color) -> some View {
        HStack {
            Button { dismiss() } label: {
                Text("Cancel")
                    .font(.headline)
                    .frame(minWidth: Metrics.minTapTarget, minHeight: Metrics.minTapTarget, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Spacer()

            // Ekranda başlık yok; VoiceOver yine de hangi formda olduğunu duysun.
            Text(viewModel.title)
                .font(.headline)
                .opacity(0)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            Button("Save") {
                Task {
                    if await viewModel.save() { dismiss() }
                }
            }
            .buttonStyle(.pill(tint: ink, content: field))
            .fixedSize()
            .disabled(!viewModel.canSave)
        }
        .padding(.top, 8)
    }

    private func iconSection(ink: Color, field: Color) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 6)
        let symbols = viewModel.featuredSymbols + (viewModel.showsAllIcons ? viewModel.moreSymbols : [])

        return VStack(alignment: .leading, spacing: 14) {
            Text("Icon")
                .displayFont(.headline)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(symbols, id: \.self) { symbol in
                    let isSelected = viewModel.icon == symbol
                    Button {
                        viewModel.icon = symbol
                    } label: {
                        HabitIcon(name: symbol)
                            .font(.title3)
                            .foregroundStyle(isSelected ? field : ink)
                            .frame(maxWidth: .infinity, minHeight: Metrics.minTapTarget)
                            .aspectRatio(1, contentMode: .fit)
                            .background(
                                isSelected ? ink : ink.opacity(0.1),
                                in: .rect(cornerRadius: Radius.button, style: .continuous)
                            )
                            .contentShape(.rect(cornerRadius: Radius.button))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(symbol)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            // İkonların kendisi metin değil; en büyük boyutlarda hücreden taşmasınlar.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            Button(viewModel.showsAllIcons ? "Fewer icons" : "More icons") {
                viewModel.showsAllIcons.toggle()
            }
            .buttonStyle(.pill(.outlined, tint: ink))
        }
    }

    private func colorSection(ink: Color) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

        return VStack(alignment: .leading, spacing: 14) {
            Text("Color")
                .displayFont(.headline)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(HabitColor.allCases, id: \.self) { color in
                    let isSelected = viewModel.color == color
                    Button {
                        viewModel.color = color
                    } label: {
                        RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                            .fill(color.field)
                            .frame(minHeight: Metrics.minTapTarget)
                            .overlay {
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(color.ink)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(color.rawValue.capitalized)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(14)
            .background(Color(hex: 0x15171C), in: .rect(cornerRadius: Radius.card, style: .continuous))
        }
    }
}

private struct UnderlinedField: View {
    let label: String
    let prompt: String
    @Binding var text: String
    let ink: Color
    let isTitle: Bool
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .accessibilityHidden(true)

            Group {
                if isTitle {
                    // Uzun isimler tek satırda kesilmesin diye dikey eksen; isim yine tek satırlık
                    // bir değer, Return yeni satır yerine klavyeyi kapatıyor.
                    TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(ink.opacity(0.4)), axis: .vertical)
                        .displayFont(.title)
                        .lineLimit(1...4)
                        .textInputAutocapitalization(.sentences)
                        .submitLabel(.done)
                        .focused($isFocused)
                        .onChange(of: text) { _, newValue in
                            guard newValue.contains("\n") else { return }
                            text = newValue.replacingOccurrences(of: "\n", with: "")
                            isFocused = false
                        }
                } else {
                    TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(ink.opacity(0.4)), axis: .vertical)
                        .font(.title3.weight(.medium))
                        .lineLimit(1...3)
                }
            }
            // NEDEN? prompt verilince TextField etiketini VoiceOver'a vermiyor; sadece
            // placeholder okunuyordu.
            .accessibilityLabel(label)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(ink).frame(height: 2.5)
            }
        }
    }
}

// NEDEN #if DEBUG? Preview verisi (AppContainer.preview, Habit.previewList) sadece
// Debug derlemesinde var; Release derlemesi bunlar olmadan da derlenmeli.
#if DEBUG
#Preview("Create") {
    let container = AppContainer.preview()
    HabitFormView(viewModel: container.viewModelFactory.makeFormViewModel(mode: .create))
}

#Preview("Edit") {
    let container = AppContainer.preview()
    HabitFormView(viewModel: container.viewModelFactory.makeFormViewModel(mode: .edit(.previewList[0])))
}
#endif
