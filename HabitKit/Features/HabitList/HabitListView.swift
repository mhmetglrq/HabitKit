//
//  HabitListView.swift
//  HabitKit
//

import SwiftUI

struct HabitListView: View {
    @State private var viewModel: HabitListViewModel
    @State private var isShowingForm = false
    @State private var isShowingPaywall = false
    @State private var isShowingSuggestions = false
    @State private var path: [Habit] = []

    @Environment(ViewModelFactory.self) private var factory
    @Environment(\.scenePhase) private var scenePhase

    init(viewModel: HabitListViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("Habits")
                .background(Color(.systemGroupedBackground))
                .toolbar { toolbarContent }
                .navigationDestination(for: Habit.self) { habit in
                    HabitDetailView(viewModel: factory.makeDetailViewModel(habit: habit))
                }
        }
        // NEDEN? Detayda işaretleme, düzenleme ya da silme yapılmış olabilir; geri dönünce
        // liste ve Life Grid güncel veriyi göstersin.
        .onChange(of: path) { old, new in
            if new.count < old.count { reload() }
        }
        .sheet(isPresented: $isShowingForm, onDismiss: reload) {
            HabitFormView(viewModel: factory.makeFormViewModel(mode: .create))
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
        }
        // Önerilerden eklenen alışkanlıklar listeye yansısın diye kapanınca yenilenir.
        .sheet(isPresented: $isShowingSuggestions, onDismiss: reload) {
            if let suggestionsViewModel = factory.makeSuggestionsViewModel() {
                SuggestionsView(viewModel: suggestionsViewModel)
            }
        }
        .task { await viewModel.load() }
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let loadError = viewModel.loadError, !viewModel.hasLoaded {
            ContentUnavailableView {
                Label("Couldn't load habits", systemImage: "exclamationmark.triangle")
            } description: {
                Text(loadError)
            } actions: {
                Button("Retry", action: reload)
                    .buttonStyle(.borderedProminent)
            }
        } else if viewModel.habits.isEmpty {
            ContentUnavailableView {
                Label("No habits yet", systemImage: "square.grid.3x3.fill")
            } description: {
                Text("Add your first habit and start filling your grid.")
            } actions: {
                VStack(spacing: 12) {
                    Button("Add Habit", action: addTapped)
                        .buttonStyle(.borderedProminent)
                    if factory.isSuggestionsAvailable {
                        Button("Get AI Suggestions", systemImage: "sparkles") {
                            isShowingSuggestions = true
                        }
                    }
                }
            }
        } else {
            habitList
        }
    }

    private var habitList: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                LifeGridCard(
                    todayProgress: viewModel.todayProgress,
                    today: viewModel.today,
                    intensity: viewModel.lifeIntensity(on:)
                )

                ForEach(viewModel.habits) { habit in
                    HabitCard(habit: habit, today: viewModel.today) {
                        Task { await viewModel.toggleToday(habit) }
                    }
                    // NEDEN onTapGesture, NavigationLink değil? NavigationLink kartın içindeki
                    // CheckButton'a dokunuşu da yakalayıp detaya giderdi. Parent tap'te ise
                    // iç Button önceliği korur; grid dahil kartın geri kalanı detayı açar.
                    .contentShape(.rect(cornerRadius: 20))
                    .onTapGesture { path.append(habit) }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("HabitCard")
                    .accessibilityAction(named: "Show details") { path.append(habit) }
                }
            }
            .padding()
        }
        .refreshable { await viewModel.load() }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if factory.isSuggestionsAvailable {
            ToolbarItem(placement: .topBarLeading) {
                Button("Suggestions", systemImage: "sparkles") {
                    isShowingSuggestions = true
                }
            }
        }
        ToolbarItem(placement: .primaryAction) {
            // NEDEN disabled değil? Pasif bir buton neden çalışmadığını anlatmaz;
            // limitteyken dokunmak paywall'u açıp sebebini gösteriyor.
            Button("Add Habit", systemImage: "plus", action: addTapped)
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

    private func reload() {
        Task { await viewModel.load() }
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
