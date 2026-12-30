//
//  SettingsView.swift
//  HabitKit
//

import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @State private var viewModel: SettingsViewModel
    /// Arşiv bu listeden okunur ve yazılır; Today kapanınca yeniden yüklenir.
    let habits: HabitListViewModel
    @State private var exportFile: BackupFile?
    @State private var isExporting = false
    @State private var isImporting = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    init(viewModel: SettingsViewModel, habits: HabitListViewModel) {
        _viewModel = State(initialValue: viewModel)
        self.habits = habits
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Habits") {
                    NavigationLink {
                        ArchivedHabitsView(viewModel: habits)
                    } label: {
                        LabeledContent("Archive", value: "\(habits.archivedHabits.count)")
                    }
                }
                .listRowBackground(Color.surface)

                Section {
                    Button("Export Backup", systemImage: "square.and.arrow.up") {
                        Task {
                            exportFile = await viewModel.exportFile()
                            isExporting = exportFile != nil
                        }
                    }
                    Button("Import Backup", systemImage: "square.and.arrow.down") { isImporting = true }
                    LabeledContent("iCloud Drive", value: autoBackupText)
                        .accessibilityIdentifier("icloud-backup-status")
                } header: {
                    Text("Backup")
                } footer: {
                    Text("A JSON file with your habits, their days and your kilims. With iCloud Drive on, Kilim saves one every day and keeps the last 7.")
                }
                .listRowBackground(Color.surface)

                Section("Notifications") {
                    LabeledContent("Reminders", value: notificationText)
                    Button("Open Notification Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
                .listRowBackground(Color.surface)

                Section("Privacy") {
                    if viewModel.isSuggestionsAvailable {
                        Toggle("AI suggestions", isOn: $viewModel.isAIAllowed)
                            .tint(.green)
                            .accessibilityIdentifier("ai-consent-toggle")
                    }
                    Text(viewModel.privacyText)
                        .font(.subheadline)
                    if let url = AppConfig.privacyPolicyURL {
                        Link("Privacy Policy", destination: url)
                    }
                }
                .listRowBackground(Color.surface)

                Section {
                    LabeledContent("Version", value: viewModel.version)
                }
                .listRowBackground(Color.surface)
            }
            // Uygulamanın zemin ve kart renkleri; butonlar mavi değil metin renginde.
            .scrollContentBackground(.hidden)
            .background(Color.appBackground.ignoresSafeArea())
            .tint(.primary)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileExporter(isPresented: $isExporting, document: exportFile, contentType: .json,
                          defaultFilename: viewModel.exportFileName) { result in
                if case .failure(let error) = result { viewModel.errorMessage = error.localizedDescription }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url): Task { await viewModel.prepareImport(from: url) }
                case .failure(let error): viewModel.errorMessage = error.localizedDescription
                }
            }
            .alert("Import this backup?", isPresented: isShowingImport, presenting: viewModel.pendingImport) { plan in
                if plan.isEmpty {
                    Button("OK", role: .cancel) { viewModel.cancelImport() }
                } else {
                    Button("Import") { Task { await viewModel.confirmImport() } }
                    Button("Cancel", role: .cancel) { viewModel.cancelImport() }
                }
            } message: { plan in
                Text(plan.summary)
            }
            .alert(viewModel.message ?? "", isPresented: isShowingMessage) {
                Button("OK", role: .cancel) {}
            }
            .alert("Something went wrong", isPresented: isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .task { await viewModel.refresh() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await viewModel.refresh() } }
            }
        }
    }

    private var autoBackupText: String {
        switch viewModel.autoBackupStatus {
        case .unavailable: "Off"
        case .none: "Daily"
        case .last(let date): "Last: \(date.formatted(.dateTime.month(.abbreviated).day()))"
        }
    }

    private var notificationText: String {
        switch viewModel.notificationStatus {
        case .authorized: "On"
        case .denied: "Off"
        case .notDetermined: "Not set"
        }
    }

    private var isShowingImport: Binding<Bool> {
        Binding(get: { viewModel.pendingImport != nil }, set: { if !$0 { viewModel.cancelImport() } })
    }

    private var isShowingMessage: Binding<Bool> {
        Binding(get: { viewModel.message != nil }, set: { if !$0 { viewModel.message = nil } })
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
    }
}
