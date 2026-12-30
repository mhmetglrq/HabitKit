//
//  HabitListView.swift
//  HabitKit
//

import SwiftUI
import UniformTypeIdentifiers

struct HabitListView: View {
    @State private var viewModel: HabitListViewModel
    @State private var isShowingForm = false
    @State private var isShowingPaywall = false
    @State private var isShowingSuggestions = false
    @State private var opensFormAfterSuggestions = false
    @State private var isShowingKilims = false
    @State private var isShowingArchive = false
    @State private var isShowingSettings = false
    /// Sürüklenen kart.
    @State private var dragging: UUID?
    @State private var path: [Habit] = []

    @Environment(ViewModelFactory.self) private var factory
    // Preview'larda yok; bildirime dokunma gibi URL dışı yönlendirmeler.
    @Environment(DeepLinkInbox.self) private var deepLinks: DeepLinkInbox?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(viewModel: HabitListViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.appBackground.ignoresSafeArea())
                // NEDEN gizli? Tasarımda başlık ve butonlar içerikle birlikte kayıyor.
                // Bar sadece bu ekranda gizli; detaya geçince sistemin geri butonu görünür.
                .toolbar(.hidden, for: .navigationBar)
                .opaqueTopEdge(.appBackground)
                .navigationTitle("Today")
                .navigationDestination(for: Habit.self) { habit in
                    HabitDetailView(viewModel: factory.makeDetailViewModel(habit: habit))
                }
        }
        // NEDEN? Detayda işaretleme, düzenleme ya da silme yapılmış olabilir; geri dönünce
        // liste ve haftalık özet güncel veriyi göstersin.
        .onChange(of: path) { old, new in
            if new.count < old.count { reload() }
        }
        // NEDEN tam ekran? Form seçilen rengi tüm ekrana yayıyor; sheet'te üst kısım
        // karartılmış arka planda kalıp durum çubuğu renkli zeminden kopuyordu.
        .fullScreenCover(isPresented: $isShowingForm, onDismiss: reload) {
            HabitFormView(viewModel: factory.makeFormViewModel(mode: .create, existingColors: viewModel.habits.map(\.color)))
        }
        // Paywall tam ekran: koyu zemin durum çubuğunun arkasına kadar uzansın.
        .fullScreenCover(isPresented: $isShowingPaywall) {
            PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
        }
        // Önerilerden eklenen alışkanlıklar listeye yansısın diye kapanınca yenilenir.
        .sheet(isPresented: $isShowingSuggestions, onDismiss: {
            reload()
            // Hak bitince "Add a habit yourself": sheet kapandıktan sonra form açılır.
            if opensFormAfterSuggestions {
                opensFormAfterSuggestions = false
                addTapped()
            }
        }) {
            if let suggestionsViewModel = factory.makeSuggestionsViewModel() {
                SuggestionsView(viewModel: suggestionsViewModel) {
                    opensFormAfterSuggestions = true
                    isShowingSuggestions = false
                }
            }
        }
        .sheet(isPresented: $isShowingKilims) {
            KilimCollectionView(
                current: viewModel.currentKilim,
                past: viewModel.pastKilims,
                today: CalendarDay(viewModel.today)
            )
        }
        .sheet(isPresented: $isShowingArchive, onDismiss: reload) {
            NavigationStack {
                ArchivedHabitsView(viewModel: viewModel)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isShowingArchive = false }
                        }
                    }
            }
        }
        .fullScreenCover(isPresented: $viewModel.showsOnboarding, onDismiss: reload) {
            OnboardingView(viewModel: factory.makeOnboardingViewModel())
        }
        .sheet(isPresented: $isShowingSettings, onDismiss: reload) {
            SettingsView(viewModel: factory.makeSettingsViewModel(), habits: viewModel)
        }
        .task { await viewModel.load() }
        // Widget'lardan gelen adresler: detay, ana ekran ya da form.
        .onOpenURL { url in
            guard let link = DeepLink(url: url) else { return }
            Task { await open(link) }
        }
        // Bildirime dokunma: soğuk açılışta link ekran kurulmadan gelmiş olabilir, ilk değer de okunur.
        .onChange(of: deepLinks?.pending, initial: true) { _, link in
            guard let link else { return }
            deepLinks?.pending = nil
            Task { await open(link) }
        }
        // NEDEN? Uygulama arka plandayken gün değişmiş ya da veri başka yerden değişmiş olabilir.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
        // NEDEN? Uygulama açıkken gece yarısı geçerse "bugün" hücresi ve yüzdesi kaymalı.
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                await viewModel.load()
            }
        }
        .alert("Something went wrong", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.showsInitialLoading {
            ProgressView()
                .controlSize(.large)
        } else if let loadError = viewModel.loadError, !viewModel.hasLoaded {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    MessageCard(
                        systemImage: "exclamationmark.triangle",
                        title: "Couldn't load habits",
                        message: loadError
                    ) {
                        Button("Retry", action: reload)
                            .buttonStyle(.pill())
                    }
                }
                .padding(16)
            }
        } else {
            habitList
        }
    }

    private var habitList: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                header

                if viewModel.habits.isEmpty {
                    emptyState
                } else {
                    let progress = viewModel.todayProgress
                    KilimCard(
                        week: viewModel.currentKilim,
                        done: progress.done,
                        expected: progress.expected,
                        message: viewModel.kilimMessage,
                        celebration: viewModel.celebration,
                        weaveFeedback: viewModel.weaveFeedback
                    )
                    .contentShape(.rect(cornerRadius: Radius.card))
                    .onTapGesture { isShowingKilims = true }
                    .accessibilityAction { isShowingKilims = true }

                    ForEach(viewModel.habits) { habit in
                        HabitCard(habit: habit, today: viewModel.today) {
                            Task { await viewModel.toggleToday(habit) }
                        }
                        // NEDEN onTapGesture, NavigationLink değil? NavigationLink kartın içindeki
                        // CheckButton'a dokunuşu da yakalayıp detaya giderdi. Parent tap'te ise
                        // iç Button önceliği korur; grid dahil kartın geri kalanı detayı açar.
                        .contentShape(.rect(cornerRadius: Radius.card))
                        .onTapGesture { path.append(habit) }
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("HabitCard")
                        .accessibilityAction(named: "Show details") { path.append(habit) }
                        .accessibilityAction(named: "Move up") { Task { await viewModel.move(habit, by: -1) } }
                        .accessibilityAction(named: "Move down") { Task { await viewModel.move(habit, by: 1) } }
                        // Basılı tutup sürükleyerek sıralama; sıra bırakınca yazılır.
                        // NEDEN kart menüsü yok? Basılı tutmayı menü alıp sürüklemeyi engelliyordu;
                        // arşivleme detay ekranında.
                        .onDrag {
                            dragging = habit.id
                            return NSItemProvider(object: habit.id.uuidString as NSString)
                        }
                        .onDrop(of: [.text], delegate: CardDropDelegate(target: habit.id, dragging: $dragging, viewModel: viewModel))
                    }
                }

                if !viewModel.archivedHabits.isEmpty {
                    Button("Archived (\(viewModel.archivedHabits.count))") { isShowingArchive = true }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondaryText)
                        .padding(.top, 8)
                        .accessibilityIdentifier("archived-link")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .animation(.snappy, value: viewModel.habits.map(\.id))
            // Kartların arasına ya da dışına bırakılsa da sıra yazılsın.
            .onDrop(of: [.text], delegate: CardDropDelegate(target: nil, dragging: $dragging, viewModel: viewModel))
        }
        .refreshable { await viewModel.load() }
    }

    private var header: some View {
        // NEDEN AnyLayout? En büyük yazı boyutlarında başlık ve butonlar yan yana sığmıyor;
        // butonlar başlığın üstüne geçiyor, başlık tam genişliği kullanıyor.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 12))

        return layout {
            if dynamicTypeSize.isAccessibilitySize { headerButtons }
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.today, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.secondaryText)
                Text("Today")
                    .displayFont(.largeTitle)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !dynamicTypeSize.isAccessibilitySize { headerButtons }
        }
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var headerButtons: some View {
        HStack(spacing: 10) {
            Button { isShowingSettings = true } label: {
                Image(systemName: "gearshape.fill")
            }
            .buttonStyle(SquareIconButtonStyle(background: .surface, foreground: .primary))
            // Açık zeminde beyaz kutu kayboluyordu; ince kenar ayırıyor.
            .overlay {
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .strokeBorder(Color.secondaryText.opacity(0.35), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .accessibilityLabel("Settings")
            if factory.isSuggestionsAvailable {
                Button { isShowingSuggestions = true } label: {
                    Image(systemName: "sparkles")
                }
                .buttonStyle(SquareIconButtonStyle(background: .surface, foreground: .primary))
                .accessibilityLabel("Suggestions")
            }
            // NEDEN disabled değil? Pasif bir buton neden çalışmadığını anlatmaz;
            // limitteyken dokunmak paywall'u açıp sebebini gösteriyor.
            Button(action: addTapped) {
                Image(systemName: "plus")
            }
            .buttonStyle(SquareIconButtonStyle(background: .primary, foreground: Color(.systemBackground)))
            .accessibilityLabel("Add Habit")
        }
    }

    private var emptyState: some View {
        MessageCard(
            systemImage: "square.grid.3x3",
            title: "No habits yet",
            message: "Add your first habit and start filling your grid."
        ) {
            Button("Add Habit", action: addTapped)
                .buttonStyle(.pill())
            if factory.isSuggestionsAvailable {
                Button {
                    isShowingSuggestions = true
                } label: {
                    Label("Get AI Suggestions", systemImage: "sparkles")
                }
                .buttonStyle(.pill(.outlined))
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }

    private func addTapped() {
        if viewModel.canAddHabit {
            isShowingForm = true
        } else {
            isShowingPaywall = true
        }
    }

    private func open(_ link: DeepLink) async {
        // Açık bir form, paywall ya da öneri ekranı gelen adresin önünde kalmasın.
        isShowingForm = false
        isShowingPaywall = false
        isShowingSuggestions = false
        isShowingKilims = false
        isShowingArchive = false
        isShowingSettings = false

        switch link {
        case .home:
            path = []
        case .newHabit:
            path = []
            await viewModel.load()
            addTapped()
        case .habit(let id):
            // NEDEN önce load? Widget'tan yeni işaretlenmiş olabilir; detay güncel veriyle açılsın.
            await viewModel.load()
            if let habit = viewModel.habits.first(where: { $0.id == id }) {
                path = [habit]
            } else {
                path = []
            }
        }
    }

    private func reload() {
        Task { await viewModel.load() }
    }
}

/// Sürüklenen kart başka bir kartın üstüne gelince yer değiştirir; bırakınca sıra kaydedilir.
private struct CardDropDelegate: DropDelegate {
    /// nil: listenin kendisi (sadece kaydeder).
    let target: UUID?
    @Binding var dragging: UUID?
    let viewModel: HabitListViewModel

    func dropEntered(info: DropInfo) {
        guard let dragging, let target else { return }
        viewModel.move(dragging, to: target)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        guard dragging != nil else { return false }
        dragging = nil
        Task { await viewModel.saveOrder() }
        return true
    }
}

// NEDEN #if DEBUG? Preview verisi (AppContainer.preview, Habit.previewList) sadece
// Debug derlemesinde var; Release derlemesi bunlar olmadan da derlenmeli.
#if DEBUG
#Preview("Habits") {
    let container = AppContainer.preview()
    HabitListView(viewModel: container.viewModelFactory.makeHabitListViewModel())
        .environment(container.viewModelFactory)
}

#Preview("Empty") {
    let container = AppContainer.preview(habits: [])
    HabitListView(viewModel: container.viewModelFactory.makeHabitListViewModel())
        .environment(container.viewModelFactory)
}
#endif
