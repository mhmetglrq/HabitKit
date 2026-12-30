//
//  SuggestionsView.swift
//  HabitKit
//

import SwiftUI

struct SuggestionsView: View {
    @State private var viewModel: SuggestionsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var isGoalFocused: Bool
    /// Hak bitince elle eklemeye geçiş; sheet kapanır, form açılır.
    private let onAddManually: () -> Void

    init(viewModel: SuggestionsViewModel, onAddManually: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: viewModel)
        self.onAddManually = onAddManually
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                // İzin verilmeden ne hedef alanı ne de "Suggest" görünür; hiçbir istek gidemez.
                if viewModel.needsConsent {
                    consentContent
                } else {
                    goalCard
                    stateContent
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Color.appBackground.ignoresSafeArea())
        .animation(.snappy, value: viewModel.state)
        // Paywall tam ekran: koyu zemin durum çubuğunun arkasına kadar uzansın.
        .fullScreenCover(isPresented: $viewModel.limitReached) {
            PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
        }
        .alert("Something went wrong", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        // NEDEN? Sheet kapandıktan sonra uzun bir istek arka planda boşuna sürmesin.
        .onDisappear { viewModel.cancel() }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("What’s next?")
                .displayFont(.largeTitle)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { dismiss() } label: {
                Text("Close")
                    .font(.headline)
                    .frame(minWidth: Metrics.minTapTarget, minHeight: Metrics.minTapTarget, alignment: .trailing)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 20)
    }

    private var consentContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "sparkles")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text("Before you get AI suggestions")
                .displayFont(.title2)
                .accessibilityAddTraits(.isHeader)
            Text("Your goal, your habit names and how often you did them are sent to our server and to OpenAI to create suggestions. A random ID is used for the daily limit.")
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
            Text("You can turn this off anytime in Settings.")
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
            if let url = AppConfig.privacyPolicyURL {
                Link("Privacy Policy", destination: url)
                    .font(.subheadline.weight(.semibold))
                    .underline()
                    .accessibilityIdentifier("ai-consent-privacy-policy")
            }
            VStack(spacing: 10) {
                Button("Allow") { viewModel.allowAI() }
                    .buttonStyle(.pill())
                    .accessibilityIdentifier("ai-consent-allow")
                Button("Not now") { dismiss() }
                    .buttonStyle(.pill(.outlined))
                    .accessibilityIdentifier("ai-consent-not-now")
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
    }

    private var goalCard: some View {
        // En büyük yazı boyutlarında buton alanın yanına sığmıyor; alta iniyor.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))

        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your goal, optional")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondaryText)
                    .accessibilityHidden(true)
                TextField("Your goal, optional", text: $viewModel.goal,
                          prompt: Text("e.g. Sleep better"), axis: .vertical)
                    .font(.title3.weight(.bold))
                    .lineLimit(1...4)
                    .focused($isGoalFocused)
                    .disabled(viewModel.isLoading)
                    // prompt verilince etiket VoiceOver'a gitmiyor; açıkça veriyoruz.
                    .accessibilityLabel("Your goal, optional")
                // Sayaç sadece yazarken görünür; boş kartı kalabalıklaştırmasın.
                if !viewModel.goal.isEmpty {
                    Text("\(viewModel.goalLength)/\(viewModel.goalLimit)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(viewModel.goalLength >= viewModel.goalLimit ? Color.orange : Color.secondaryText)
                        .accessibilityLabel("\(viewModel.goalLength) of \(viewModel.goalLimit) characters")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("Suggest") {
                isGoalFocused = false
                viewModel.fetch()
            }
            .buttonStyle(.pill())
            .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: false)
            .disabled(viewModel.isLoading || viewModel.isDailyLimitReached)
        }
        .padding(16)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
    }

    @ViewBuilder
    private var stateContent: some View {
        // Başlık gelmediyse hiçbir şey gösterilmez; hak bitince aşağıdaki kart anlatıyor.
        if let remaining = viewModel.remainingText, !viewModel.isDailyLimitReached {
            Text(remaining)
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
                .padding(.horizontal, 4)
                .accessibilityIdentifier("ai-quota")
        }
        switch viewModel.state {
        case .idle:
            Text("Leave the goal empty for general ideas. Habits you already track won't be suggested again.")
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
                .padding(.horizontal, 4)

        case .loading:
            MessageCard(title: "Thinking…", message: "This usually takes less than a minute.") {
                ProgressView()
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                Button("Cancel") { viewModel.cancel() }
                    .buttonStyle(.pill(.outlined))
            }

        case .loaded(let suggestions):
            ForEach(suggestions) { suggestion in
                SuggestionCard(
                    suggestion: suggestion,
                    isAdded: viewModel.isAdded(suggestion)
                ) {
                    Task { await viewModel.add(suggestion) }
                }
            }
            Text("General wellness ideas, not medical advice.")
                .font(.footnote)
                .foregroundStyle(Color.secondaryText)
                .padding(.horizontal, 4)

        case .support(let message):
            // NEDEN sade? Bu bir hata ya da başarı değil: tekrar deneme ve kutlama yok.
            MessageCard(systemImage: "heart", title: "We're here for you", message: message) {
                EmptyView()
            }
            .accessibilityIdentifier("ai-support-message")

        case .empty:
            MessageCard(
                systemImage: "sparkles",
                title: "No new suggestions",
                message: "You may already track everything the AI came up with. Try a different goal."
            ) {
                Button("Try again") { viewModel.fetch() }
                    .buttonStyle(.pill(.outlined))
            }

        case .failed(.dailyLimitReached):
            // NEDEN ayrı? Bu bir arıza değil; yarın tekrar denenebilir, elle ekleme hep açık.
            MessageCard(
                systemImage: "moon.zzz",
                title: "That's all for today",
                message: viewModel.failureMessage ?? ""
            ) {
                Button("Add a habit yourself", action: onAddManually)
                    .buttonStyle(.pill())
            }

        case .failed:
            MessageCard(
                systemImage: "exclamationmark.triangle",
                title: "Couldn't get suggestions",
                message: viewModel.failureMessage ?? ""
            ) {
                Button("Try again") { viewModel.fetch() }
                    .buttonStyle(.pill())
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
}

struct SuggestionCard: View {
    let suggestion: HabitSuggestion
    let isAdded: Bool
    let onAdd: () -> Void

    var body: some View {
        let field = suggestion.color.field
        let ink = suggestion.color.ink

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                HabitIcon(name: suggestion.icon)
                    .font(.title2)
                    .frame(minWidth: 32)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(suggestion.name)
                        .displayFont(.title3)
                        .fixedSize(horizontal: false, vertical: true)
                    if !suggestion.details.isEmpty {
                        Text(suggestion.details)
                            .font(.subheadline.weight(.medium))
                    }
                }
            }

            if !suggestion.reason.isEmpty {
                Text(suggestion.reason)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let sources = Self.sourcesText(suggestion.sources) {
                Text(sources)
                    .font(.footnote.weight(.medium))
                    .tint(ink)
            }

            // NEDEN disabled değil? Pasif buton soluklaşıyor; tasarımda "Added" tam renkli
            // çerçeve. Tekrar eklemeyi ViewModel zaten engelliyor.
            Button(isAdded ? "Added" : "Add habit", action: onAdd)
                .buttonStyle(.pill(isAdded ? .outlined : .filled, tint: ink, content: field))
                .allowsHitTesting(!isAdded)
                .accessibilityLabel(isAdded ? "Added \(suggestion.name)" : "Add \(suggestion.name)")
        }
        .foregroundStyle(ink)
        .padding(16)
        .background(field, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .animation(.snappy, value: isAdded)
    }

    /// "Source: cdc.gov"; her alan adı kendi adresine link.
    static func sourcesText(_ sources: [URL]) -> AttributedString? {
        guard !sources.isEmpty else { return nil }
        var text = AttributedString(sources.count == 1 ? "Source: " : "Sources: ")
        for (index, url) in sources.enumerated() {
            if index > 0 { text += AttributedString(", ") }
            var link = AttributedString(displayHost(url))
            link.link = url
            link.underlineStyle = .single
            text += link
        }
        return text
    }

    static func displayHost(_ url: URL) -> String {
        let host = url.host()?.lowercased() ?? url.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

#if DEBUG
#Preview("Loaded") {
    SuggestionsView(viewModel: AppContainer.preview(habits: []).previewSuggestionsViewModel())
}
#endif
