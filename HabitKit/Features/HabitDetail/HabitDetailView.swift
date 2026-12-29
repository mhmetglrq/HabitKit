//
//  HabitDetailView.swift
//  HabitKit
//

import SwiftUI

struct HabitDetailView: View {
    @State private var viewModel: HabitDetailViewModel
    @State private var isEditing = false
    @State private var isConfirmingDelete = false

    @Environment(ViewModelFactory.self) private var factory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL
    // Dev seri sayısı da yazı boyutuyla büyüsün; minimumScaleFactor satıra sığdırır.
    @ScaledMetric(relativeTo: .largeTitle) private var streakSize: CGFloat = 112

    init(viewModel: HabitDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        let habit = viewModel.habit
        let field = habit.color.field
        let ink = habit.color.ink

        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(habit.name)
                        .displayFont(.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !habit.details.isEmpty {
                        Text(habit.details)
                            .font(.body.weight(.medium))
                    }
                    if viewModel.showsRemindersOff {
                        // NEDEN saat yerine bu? Saat gösterilirse kullanıcı bildirimin geleceğini sanar.
                        Button(action: openNotificationSettings) {
                            Label("Notifications off", systemImage: "bell.slash.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: Metrics.minTapTarget)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Reminder, notifications off")
                        .accessibilityHint("Opens Settings")
                        .accessibilityIdentifier("reminder-off")
                    } else if let reminder = viewModel.reminderSummary {
                        Label(reminder, systemImage: "bell.fill")
                            .font(.subheadline.weight(.semibold))
                            .padding(.top, 6)
                            .accessibilityLabel("Reminder, \(reminder)")
                    }
                    stats
                    if let progress = viewModel.weekProgress {
                        Text(progress)
                            .font(.headline)
                            .accessibilityIdentifier("week-progress")
                    }
                }

                if let since = viewModel.pausedSince {
                    pausedCard(since: since, ink: ink)
                }

                MonthCalendarView(viewModel: viewModel, ink: ink, field: field)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Last 12 months")
                        .displayFont(.headline)
                        .accessibilityAddTraits(.isHeader)
                    // Sadece görüntüleme: değiştirmek için yukarıdaki takvim var.
                    StaticHabitGrid(weeks: 53, color: ink, isFilled: { viewModel.isCompleted(on: $0) }, today: viewModel.today,
                                    isPaused: { viewModel.isPaused(on: $0) })
                }

                VStack(spacing: 12) {
                    if !viewModel.isPaused {
                        Button("Pause habit") { Task { await viewModel.pause() } }
                            .buttonStyle(.pill(.outlined, tint: ink))
                            .disabled(viewModel.isChangingPause)
                    }
                    Button("Archive habit") { Task { await viewModel.archive() } }
                        .buttonStyle(.pill(.outlined, tint: ink))
                        .disabled(viewModel.isArchiving)
                    Button("Delete habit") { isConfirmingDelete = true }
                        .buttonStyle(.pill(.outlined, tint: ink))
                        .disabled(viewModel.isDeleting)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(field.ignoresSafeArea())
        // NEDEN açık şema? Alan renkleri iki modda da açık; koyu modda durum çubuğu ve
        // sistem kontrolleri beyaz kalsaydı renkli zeminde okunmazdı.
        .environment(\.colorScheme, .light)
        .toolbarColorScheme(.light, for: .navigationBar)
        // NEDEN sistem bar'ı? Kendi geri butonumuzu yazsaydık kenardan kaydırarak geri
        // dönme hareketi bozulurdu. Bar'ın zemini alan rengiyle opak: kaydırılan içerik
        // durum çubuğunun ve butonların arkasında görünmesin.
        .toolbarBackground(field, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .scrollEdgeEffectHidden(true, for: .top)
        .navigationBarTitleDisplayMode(.inline)
        .tint(ink)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { isEditing = true }
                    .fontWeight(.bold)
            }
        }
        .animation(.snappy, value: viewModel.habit.completedDays)
        .animation(.snappy, value: viewModel.habit.pauses)
        .confirmationDialog(
            "Delete \u{201C}\(habit.name)\u{201D}?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await viewModel.delete() }
            }
        } message: {
            Text("This removes the habit and its entire history.")
        }
        // NEDEN tam ekran? Form seçilen rengi tüm ekrana yayıyor; sheet'te üst kısım
        // karartılmış arka planda kalıp durum çubuğu renkli zeminden kopuyordu.
        .fullScreenCover(isPresented: $isEditing, onDismiss: refresh) {
            HabitFormView(viewModel: factory.makeFormViewModel(mode: .edit(viewModel.habit)))
        }
        .onChange(of: viewModel.isDeleted) { _, deleted in
            if deleted { dismiss() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .task { await viewModel.refreshNotificationStatus() }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                await viewModel.refresh()
            }
        }
        .alert("Something went wrong", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var stats: some View {
        // NEDEN AnyLayout? En büyük yazı boyutlarında dev sayının yanına açıklamalar sığmıyor;
        // alt alta geçiyorlar.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 12))

        return layout {
            Text("\(viewModel.currentStreak)")
                .font(.system(size: streakSize, weight: .black).width(.expanded))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("Current streak")
                .accessibilityValue("\(viewModel.currentStreak)")

            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 6) {
                Text(viewModel.streakUnit)
                    .accessibilityHidden(true)
                Text("\(viewModel.longestStreak) best")
                    .accessibilityLabel("Longest streak")
                    .accessibilityValue("\(viewModel.longestStreak)")
                Text(monthRateText)
            }
            .font(.headline)
            .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 14)
        }
    }

    private func pausedCard(since: Date, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text("Paused since \(since.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
            } icon: {
                Image(systemName: "pause.circle.fill")
            }
            .font(.headline)
            Text("Paused days don't count against your streak.")
                .font(.subheadline)
            Button("Resume") { Task { await viewModel.resume() } }
                .buttonStyle(.pill(.filled, tint: ink, content: viewModel.habit.color.field))
                .disabled(viewModel.isChangingPause)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ink.opacity(0.1), in: .rect(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paused-card")
    }

    private var monthRateText: String {
        // NEDEN elle? Arayüz sadece İngilizce; bölge Türkiye iken .percent "%79" yazıp
        // cümlenin geri kalanıyla çelişiyordu.
        let percent = "\(Int((viewModel.monthRate * 100).rounded()))%"
        if viewModel.isShowingCurrentMonth {
            return "\(percent) this month"
        }
        let month = viewModel.displayedMonth.formatted(.dateTime.month(.wide))
        return "\(percent) in \(month)"
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }

    private func refresh() {
        Task {
            await viewModel.refresh()
            await viewModel.refreshNotificationStatus()
        }
    }

    private func openNotificationSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
    }
}

// NEDEN #if DEBUG? Preview verisi (AppContainer.preview, Habit.previewList) sadece
// Debug derlemesinde var; Release derlemesi bunlar olmadan da derlenmeli.
#if DEBUG
#Preview {
    let container = AppContainer.preview()
    NavigationStack {
        HabitDetailView(
            viewModel: container.viewModelFactory.makeDetailViewModel(habit: .previewList[1])
        )
    }
    .environment(container.viewModelFactory)
}
#endif
