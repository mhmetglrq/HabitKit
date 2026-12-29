//
//  HabitFormViewModel.swift
//  HabitKit
//

import Foundation
import Observation

@MainActor
@Observable
final class HabitFormViewModel {
    enum Mode {
        case create
        case edit(Habit)
    }

    var name: String
    var details: String
    var icon: String
    var color: HabitColor

    /// "More icons" açık mı. Seçili ikon gizli kısımdaysa açık başlar ki seçim görünsün.
    var showsAllIcons: Bool

    /// Hedef. "Every day" seçiliyken de haftalık sayı tutulur: tekrar Weekly'ye geçince son seçim gelsin.
    var isWeekly: Bool
    private(set) var timesPerWeek: Int

    // Hatırlatıcı. Kapalıyken de saat ve günler tutulur: tekrar açınca son seçim gelsin.
    private(set) var isReminderOn: Bool
    var reminderHour: Int
    var reminderMinute: Int
    private(set) var reminderWeekdays: Set<Int>
    /// İzin reddedilmişken hatırlatıcı açılmaya çalışıldı.
    var showsNotificationsOffAlert = false
    /// Bildirimler Ayarlar'dan kapalı; açık hatırlatıcı çalışmıyor.
    private(set) var notificationsDenied = false
    private(set) var isRequestingPermission = false

    private(set) var isSaving = false
    private(set) var limitReached = false
    var errorMessage: String?

    let mode: Mode
    private let repository: HabitRepository
    private let addHabitUseCase: AddHabitUseCase
    private let permission: NotificationPermission
    private let calendar: Calendar

    /// `existingColors`: mevcut alışkanlıkların renkleri; yeni alışkanlığın varsayılan rengini seçmek için.
    init(mode: Mode, repository: HabitRepository, addHabitUseCase: AddHabitUseCase,
         permission: NotificationPermission, existingColors: [HabitColor] = [], calendar: Calendar = .current) {
        self.mode = mode
        self.repository = repository
        self.addHabitUseCase = addHabitUseCase
        self.permission = permission
        self.calendar = calendar

        let reminder: Reminder? = if case .edit(let habit) = mode { habit.reminder } else { nil }
        isReminderOn = reminder != nil
        reminderHour = (reminder ?? .default).hour
        reminderMinute = (reminder ?? .default).minute
        reminderWeekdays = (reminder ?? .default).weekdays

        let goal: HabitGoal = if case .edit(let habit) = mode { habit.goal } else { .everyDay }
        isWeekly = goal.isWeekly
        timesPerWeek = goal.isWeekly ? goal.weeklyTarget : 3

        switch mode {
        case .create:
            name = ""
            details = ""
            icon = HabitSymbols.featured[5]
            color = HabitColor.suggested(avoiding: existingColors)
        case .edit(let habit):
            name = habit.name
            details = habit.details
            icon = habit.icon
            color = habit.color
        }
        let startIcon: String = if case .edit(let habit) = mode { habit.icon } else { HabitSymbols.featured[5] }
        showsAllIcons = HabitSymbols.more.contains(startIcon)
    }

    /// Her zaman görünen ikonlar. Düzenlenen alışkanlığın ikonu (ör. AI'dan gelmiş)
    /// listede yoksa başa eklenir; yoksa seçili ikon formda hiç görünmezdi.
    var featuredSymbols: [String] {
        HabitSymbols.all.contains(initialIcon) ? HabitSymbols.featured : [initialIcon] + HabitSymbols.featured
    }

    var moreSymbols: [String] { HabitSymbols.more }

    // NEDEN başlangıç ikonu? Kullanıcı başka ikon seçince listedeki sıra kaymasın.
    private var initialIcon: String {
        if case .edit(let habit) = mode { habit.icon } else { HabitSymbols.featured[5] }
    }

    var isEditing: Bool {
        if case .edit = mode { true } else { false }
    }

    var title: String {
        isEditing ? "Edit Habit" : "New Habit"
    }

    var canSave: Bool {
        !trimmedName.isEmpty && !isSaving
    }

    /// Formun üstündeki canlı önizleme ve kaydedilecek değer aynı kaynaktan gelsin diye.
    var draft: Habit {
        switch mode {
        case .create:
            return Habit(name: trimmedName, details: trimmedDetails, icon: icon, color: color, reminder: reminder, goal: goal)
        case .edit(let original):
            // NEDEN orijinalden kopyalıyoruz? id, createdAt ve geçmiş tamamlamalar
            // düzenlemede korunmalı; sadece formdaki alanlar değişir.
            var habit = original
            habit.name = trimmedName
            habit.details = trimmedDetails
            habit.icon = icon
            habit.color = color
            habit.reminder = reminder
            habit.goal = goal
            return habit
        }
    }

    private var goal: HabitGoal {
        isWeekly ? .timesPerWeek(timesPerWeek) : .everyDay
    }

    // MARK: - Hedef

    var canDecreaseTimesPerWeek: Bool { timesPerWeek > HabitGoal.weeklyRange.lowerBound }
    var canIncreaseTimesPerWeek: Bool { timesPerWeek < HabitGoal.weeklyRange.upperBound }

    func decreaseTimesPerWeek() { if canDecreaseTimesPerWeek { timesPerWeek -= 1 } }
    func increaseTimesPerWeek() { if canIncreaseTimesPerWeek { timesPerWeek += 1 } }

    var timesPerWeekText: String { timesPerWeek == 1 ? "Once a week" : "\(timesPerWeek) times a week" }

    /// Düzenlemede hedef değiştiyse: seri saklanmıyor, yeni kurala göre baştan hesaplanacak.
    var showsGoalChangeNote: Bool {
        guard case .edit(let original) = mode else { return false }
        return original.goal != goal
    }

    private var reminder: Reminder? {
        isReminderOn ? Reminder(hour: reminderHour, minute: reminderMinute, weekdays: reminderWeekdays) : nil
    }

    // MARK: - Hatırlatıcı

    /// Gün çipleri, kullanıcının hafta başından başlayarak.
    var weekdayOrder: [Int] { Reminder.ordered(calendar: calendar) }

    func weekdayLetter(_ weekday: Int) -> String { calendar.veryShortStandaloneWeekdaySymbols[weekday - 1] }
    func weekdayName(_ weekday: Int) -> String { calendar.standaloneWeekdaySymbols[weekday - 1] }

    var reminderDaysSummary: String {
        Reminder(hour: reminderHour, minute: reminderMinute, weekdays: reminderWeekdays).daysSummary(calendar: calendar)
    }

    /// Açık hatırlatıcı izin olmadığı için gelmeyecek.
    var showsReminderWarning: Bool { isReminderOn && notificationsDenied }

    /// Son seçili gün kaldırılamaz: günsüz hatırlatıcı kapalı demek, onun için toggle var.
    func toggleWeekday(_ weekday: Int) {
        if reminderWeekdays.contains(weekday) {
            guard reminderWeekdays.count > 1 else { return }
            reminderWeekdays.remove(weekday)
        } else {
            reminderWeekdays.insert(weekday)
        }
    }

    // NEDEN izin burada, form açılırken değil? İzin, kullanıcı ne için istendiğini gördüğü anda sorulsun.
    func setReminderEnabled(_ enabled: Bool) async {
        guard enabled else {
            isReminderOn = false
            return
        }
        isRequestingPermission = true
        defer { isRequestingPermission = false }

        switch await permission.status() {
        case .authorized:
            isReminderOn = true
            notificationsDenied = false
        case .notDetermined:
            if await permission.request() {
                isReminderOn = true
                notificationsDenied = false
            } else {
                isReminderOn = false
                notificationsDenied = true
                showsNotificationsOffAlert = true
            }
        case .denied:
            isReminderOn = false
            notificationsDenied = true
            showsNotificationsOffAlert = true
        }
    }

    /// Form açılınca ve uygulama öne gelince: izin Ayarlar'dan değişmiş olabilir.
    func refreshNotificationStatus() async {
        notificationsDenied = await permission.status() == .denied
    }

    /// Başarılıysa true döner; çağıran ekranı kapatır.
    func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        defer { isSaving = false }

        do {
            if isEditing {
                try await repository.saveHabit(draft)
            } else {
                try await addHabitUseCase.add(draft)
            }
            return true
        } catch HabitLimitError.limitReached {
            limitReached = true
            errorMessage = "The free plan includes up to \(AddHabitUseCase.freeHabitLimit) habits."
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedDetails: String {
        details.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
