//
//  ReminderTests.swift
//  HabitKitTests
//

import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import HabitKit

private let istanbul = TimeZone(identifier: "Europe/Istanbul")!

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = istanbul
    return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private func habit(_ name: String, reminder: Reminder?, done: [CalendarDay] = [], id: UUID = UUID()) -> Habit {
    Habit(id: id, name: name, icon: "star", color: .green, createdAt: at(2026, 12, 1), completedDays: Set(done), reminder: reminder)
}

@Suite("Reminder Planner")
struct ReminderPlannerTests {
    // Pazartesi 28 Aralık 2026, 12:00 İstanbul.
    let now = at(2026, 12, 28, 12, 0)
    let today = CalendarDay(year: 2026, month: 12, day: 28)

    private func plan(_ habits: [Habit], now: Date? = nil) -> [PlannedReminder] {
        ReminderPlanner.plan(habits: habits, now: now ?? self.now, timeZone: istanbul)
    }

    @Test("Reminder is stored as minutes and a weekday mask")
    func storage() {
        let reminder = Reminder(hour: 8, minute: 30, weekdays: [1, 2, 7])
        #expect(reminder.minutesOfDay == 510)
        #expect(reminder.weekdayMask == 0b1000011)
        #expect(Reminder(minutesOfDay: 510, weekdayMask: 0b1000011) == reminder)
        #expect(Reminder(minutesOfDay: -1, weekdayMask: 0b1111111) == nil)
        #expect(Reminder(minutesOfDay: 510, weekdayMask: 0) == nil)
    }

    @Test("Today is skipped once its time has passed, later today is kept")
    func todayTime() {
        let morning = plan([habit("Run", reminder: Reminder(hour: 9, minute: 0, weekdays: Reminder.everyDay))])
        #expect(morning.first?.day == today.adding(days: 1))

        let evening = plan([habit("Run", reminder: Reminder(hour: 20, minute: 0, weekdays: Reminder.everyDay))])
        #expect(evening.first?.day == today)
        #expect(evening.first?.hour == 20)

        let exactlyNow = plan([habit("Run", reminder: Reminder(hour: 12, minute: 0, weekdays: Reminder.everyDay))])
        #expect(exactlyNow.first?.day == today.adding(days: 1))
    }

    @Test("Only selected weekdays get reminders")
    func weekdays() {
        // Pazartesi (2) ve cuma (6).
        let planned = plan([habit("Gym", reminder: Reminder(hour: 7, minute: 0, weekdays: [2, 6]))])
        #expect(!planned.isEmpty)
        #expect(planned.allSatisfy { [2, 6].contains($0.day.weekday) })
        #expect(planned.first?.day == CalendarDay(year: 2027, month: 1, day: 1))
    }

    @Test("A day marked done has no reminder and comes back when unmarked")
    func doneDay() {
        let reminder = Reminder(hour: 20, minute: 0, weekdays: Reminder.everyDay)
        var running = habit("Run", reminder: reminder, done: [today])
        let id = ReminderPlanner.id(habitID: running.id, day: today)

        #expect(!plan([running]).map(\.id).contains(id))

        running.toggleCompletion(on: now, calendar: { var c = Calendar(identifier: .gregorian); c.timeZone = istanbul; return c }())
        #expect(plan([running]).map(\.id).contains(id))
    }

    @Test("Habits without a reminder are not planned")
    func noReminder() {
        #expect(plan([habit("Read", reminder: nil)]).isEmpty)
    }

    @Test("Window covers at most 60 days")
    func sixtyDays() {
        // Haftada bir gün: 60 bildirim sınırına ulaşmadan pencere biter.
        let planned = plan([habit("Weekly", reminder: Reminder(hour: 7, minute: 0, weekdays: [3]))])
        let last = today.adding(days: ReminderPlanner.maxDays - 1)
        #expect(planned.allSatisfy { $0.day <= last })
        #expect(planned.count == 9)
    }

    @Test("At most 60 notifications, nearest first, shared across habits")
    func sixtyNotifications() {
        let habits = (0..<3).map { habit("Habit \($0)", reminder: Reminder(hour: 7 + $0, minute: 0, weekdays: Reminder.everyDay)) }
        let planned = plan(habits)
        #expect(planned.count == ReminderPlanner.maxNotifications)
        // 3 alışkanlık × 20 gün, yarından başlayarak.
        #expect(planned.first?.day == today.adding(days: 1))
        #expect(planned.last?.day == today.adding(days: 20))
        #expect(Set(planned.map(\.id)).count == planned.count)
        let order = planned.map { ($0.day, $0.hour) }
        #expect(zip(order, order.dropFirst()).allSatisfy { $0 <= $1 })
    }

    @Test("Only the last planned notification asks to open the app")
    func lastBody() {
        let planned = plan([habit("Run", reminder: Reminder(hour: 7, minute: 0, weekdays: Reminder.everyDay))])
        #expect(planned.last?.body == "Time for Run. Open the app to keep your reminders coming.")
        #expect(planned.dropLast().allSatisfy { $0.body == "Time for Run." })
    }

    @Test("Identifiers carry the habit and the day")
    func identifiers() {
        let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        #expect(ReminderPlanner.id(habitID: id, day: today) == "reminder.11111111-2222-3333-4444-555555555555.2026-12-28")
    }

    @Test("Days summary follows the region's week start")
    func summary() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 2
        #expect(Reminder(hour: 9, minute: 0, weekdays: Reminder.everyDay).daysSummary(calendar: calendar) == "Every day")
        #expect(Reminder(hour: 9, minute: 0, weekdays: Set(2...6)).daysSummary(calendar: calendar) == "Weekdays")
        #expect(Reminder(hour: 9, minute: 0, weekdays: [1, 7]).daysSummary(calendar: calendar) == "Weekends")
        #expect(Reminder(hour: 9, minute: 0, weekdays: [1, 2, 4]).daysSummary(calendar: calendar) == "Mon, Wed, Sun")
    }

    @Test("Notification trigger uses the Gregorian calendar on any device")
    func triggerCalendar() {
        let tomorrow = CalendarDay.today().adding(days: 1)
        let reminder = PlannedReminder(habitID: UUID(), day: tomorrow, hour: 9, minute: 15, body: "")
        let components = ReminderNotification.triggerComponents(for: reminder)
        #expect(components.calendar?.identifier == .gregorian)
        let fire = UNCalendarNotificationTrigger(dateMatching: components, repeats: false).nextTriggerDate()
        #expect(fire.map { CalendarDay($0) } == tomorrow)
    }
}

@MainActor
@Suite("Reminder Sync")
struct ReminderSyncTests {
    let now = at(2026, 12, 28, 12, 0)

    private func make(_ habits: [Habit]) -> (SyncRemindersUseCase, FakeReminderScheduler, FakeHabitRepository) {
        let repository = FakeHabitRepository(habits: habits)
        let scheduler = FakeReminderScheduler()
        let sync = SyncRemindersUseCase(repository: repository, scheduler: scheduler, now: { now }, timeZone: { istanbul })
        return (sync, scheduler, repository)
    }

    @Test("Sync schedules the plan and a second sync changes nothing")
    func idempotent() async {
        let (sync, _, _) = make([habit("Run", reminder: Reminder(hour: 20, minute: 0, weekdays: Reminder.everyDay))])

        let first = await sync.sync()
        let second = await sync.sync()

        #expect(first.scheduled.count == ReminderPlanner.maxDays)
        #expect(second == .init())
    }

    @Test("Only reminder notifications are touched")
    func onlyReminders() async {
        let (sync, scheduler, _) = make([])
        scheduler.pending = ["other.request": "x", "reminder.\(UUID().uuidString).2026-12-29": "old"]

        let changes = await sync.sync()

        #expect(changes.cancelled.count == 1)
        #expect(scheduler.pending.keys.sorted() == ["other.request"])
    }

    @Test("Marking today done cancels today's reminder; unmarking brings it back")
    func markAndUnmark() async throws {
        let running = habit("Run", reminder: Reminder(hour: 20, minute: 0, weekdays: Reminder.everyDay))
        let (sync, scheduler, repository) = make([running])
        let todayID = ReminderPlanner.id(habitID: running.id, day: CalendarDay(year: 2026, month: 12, day: 28))
        await sync.sync()
        #expect(scheduler.pending[todayID] != nil)

        try await repository.toggleCompletion(id: running.id, on: now)
        let afterMark = await sync.sync()
        #expect(afterMark.cancelled == [todayID])
        #expect(scheduler.pending[todayID] == nil)

        try await repository.toggleCompletion(id: running.id, on: now)
        let afterUnmark = await sync.sync()
        #expect(afterUnmark.scheduled.contains(todayID))
        #expect(scheduler.pending[todayID] != nil)
    }

    @Test("Changing the time replaces pending reminders")
    func timeChange() async throws {
        var running = habit("Run", reminder: Reminder(hour: 20, minute: 0, weekdays: Reminder.everyDay))
        let (sync, scheduler, repository) = make([running])
        await sync.sync()

        running.reminder = Reminder(hour: 21, minute: 30, weekdays: Reminder.everyDay)
        try await repository.saveHabit(running)
        let changes = await sync.sync()

        #expect(changes.scheduled.count == ReminderPlanner.maxDays)
        #expect(scheduler.pending.values.allSatisfy { $0.contains("21:30") })
    }

    @Test("Delivered notification of a habit done that day is removed")
    func deliveredRemoved() async {
        let day = CalendarDay(year: 2026, month: 12, day: 28)
        let running = habit("Run", reminder: Reminder(hour: 9, minute: 0, weekdays: Reminder.everyDay), done: [day])
        let reading = habit("Read", reminder: Reminder(hour: 9, minute: 0, weekdays: Reminder.everyDay))
        let (sync, scheduler, _) = make([running, reading])
        let doneID = ReminderPlanner.id(habitID: running.id, day: day)
        let openID = ReminderPlanner.id(habitID: reading.id, day: day)
        scheduler.delivered = [doneID, openID]

        await sync.sync()

        #expect(scheduler.delivered == [openID])
    }

    @Test("A failed read leaves pending reminders alone")
    func failedRead() async {
        let (sync, scheduler, repository) = make([])
        scheduler.pending = ["reminder.\(UUID().uuidString).2026-12-29": "x"]
        repository.shouldFail = true

        await sync.sync()

        #expect(scheduler.pending.count == 1)
    }

    @Test("Concurrent syncs end with the plan scheduled once")
    func concurrent() async {
        let (sync, scheduler, _) = make([habit("Run", reminder: Reminder(hour: 20, minute: 0, weekdays: Reminder.everyDay))])

        async let a = sync.sync()
        async let b = sync.sync()
        let results = await [a, b]

        #expect(results.map(\.scheduled.count).sorted() == [0, ReminderPlanner.maxDays])
        #expect(scheduler.pending.count == ReminderPlanner.maxDays)
    }
}

@MainActor
@Suite("Mark Done From Notification")
struct MarkDoneTests {
    @Test("Mark done marks an open day and is idempotent")
    func idempotent() async throws {
        let running = Habit(name: "Run", icon: "star", color: .green)
        let repository = FakeHabitRepository(habits: [running])
        let useCase = MarkHabitDoneUseCase(repository: repository)

        #expect(try await useCase.markDone(id: running.id, on: .now))
        #expect(try await useCase.markDone(id: running.id, on: .now) == false)
        #expect(repository.storedHabits[0].isCompleted(on: .now))
    }

    @Test("Mark done on a deleted habit does nothing")
    func deletedHabit() async throws {
        let repository = FakeHabitRepository()
        #expect(try await MarkHabitDoneUseCase(repository: repository).markDone(id: UUID(), on: .now) == false)
    }

    @Test("Reminder survives a save and reload through SwiftData")
    func persistence() async throws {
        let repository = SwiftDataHabitRepository(container: try HabitStore.makeInMemoryContainer())
        var running = Habit(name: "Run", icon: "star", color: .green, reminder: Reminder(hour: 6, minute: 45, weekdays: [2, 4, 6]))
        try await repository.saveHabit(running)
        #expect(try await repository.fetchHabits().first?.reminder == running.reminder)

        running.reminder = nil
        try await repository.saveHabit(running)
        #expect(try await repository.fetchHabits().first?.reminder == nil)
    }
}

@MainActor
@Suite("Reminder Form")
struct ReminderFormTests {
    private func makeForm(_ permission: FakeNotificationPermission, mode: HabitFormViewModel.Mode = .create) -> (HabitFormViewModel, FakeHabitRepository) {
        let repository = FakeHabitRepository()
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService())
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return (HabitFormViewModel(mode: mode, repository: repository, addHabitUseCase: useCase, permission: permission, calendar: calendar), repository)
    }

    @Test("First Remind me asks for permission and turns on when granted")
    func granted() async throws {
        let permission = FakeNotificationPermission(status: .notDetermined, grantsOnRequest: true)
        let (form, repository) = makeForm(permission)
        form.name = "Run"

        await form.setReminderEnabled(true)

        #expect(permission.requestCount == 1)
        #expect(form.isReminderOn)
        #expect(await form.save())
        #expect(repository.storedHabits.first?.reminder == .default)
    }

    @Test("Refused permission shows the alert and turns the toggle back off")
    func refused() async {
        let (form, _) = makeForm(FakeNotificationPermission(status: .notDetermined, grantsOnRequest: false))

        await form.setReminderEnabled(true)

        #expect(!form.isReminderOn)
        #expect(form.showsNotificationsOffAlert)
    }

    @Test("Denied permission does not ask again, shows the alert")
    func denied() async {
        let permission = FakeNotificationPermission(status: .denied)
        let (form, _) = makeForm(permission)

        await form.setReminderEnabled(true)

        #expect(permission.requestCount == 0)
        #expect(!form.isReminderOn)
        #expect(form.showsNotificationsOffAlert)
    }

    @Test("Permission turned off later keeps the reminder and shows the warning")
    func revokedLater() async {
        let reminder = Reminder(hour: 7, minute: 0, weekdays: [2, 3])
        let permission = FakeNotificationPermission(status: .authorized)
        let (form, _) = makeForm(permission, mode: .edit(Habit(name: "Run", icon: "star", color: .green, reminder: reminder)))
        await form.refreshNotificationStatus()
        #expect(form.isReminderOn)
        #expect(!form.showsReminderWarning)

        permission.current = .denied
        await form.refreshNotificationStatus()

        #expect(form.isReminderOn)
        #expect(form.showsReminderWarning)
        #expect(form.draft.reminder == reminder)
    }

    @Test("The last selected weekday cannot be removed and chips follow the week start")
    func weekdays() async {
        let (form, _) = makeForm(FakeNotificationPermission())
        #expect(form.weekdayOrder == [2, 3, 4, 5, 6, 7, 1])
        await form.setReminderEnabled(true)
        for day in 1...6 { form.toggleWeekday(day) }
        #expect(form.reminderWeekdays == [7])
        form.toggleWeekday(7)
        #expect(form.reminderWeekdays == [7])
    }

    @Test("Turning the reminder off saves no reminder")
    func turnOff() async {
        let (form, _) = makeForm(FakeNotificationPermission(), mode: .edit(Habit(name: "Run", icon: "star", color: .green, reminder: .default)))
        await form.setReminderEnabled(false)
        #expect(form.draft.reminder == nil)
    }
}

@MainActor
@Suite("Reminder Detail")
struct ReminderDetailTests {
    @Test("Detail shows notifications off instead of the time when permission is denied")
    func deniedShowsOff() async {
        let reminder = Reminder(hour: 9, minute: 0, weekdays: Set(1...7))
        let habit = Habit(name: "Run", icon: "star", color: .green, reminder: reminder)
        let permission = FakeNotificationPermission(status: .authorized)
        let detail = HabitDetailViewModel(habit: habit, repository: FakeHabitRepository(habits: [habit]), permission: permission)

        await detail.refreshNotificationStatus()
        #expect(!detail.showsRemindersOff)
        #expect(detail.reminderSummary != nil)

        permission.current = .denied
        await detail.refreshNotificationStatus()
        #expect(detail.showsRemindersOff)
    }

    @Test("Without a reminder the detail never shows notifications off")
    func noReminder() async {
        let habit = Habit(name: "Run", icon: "star", color: .green)
        let detail = HabitDetailViewModel(habit: habit, repository: FakeHabitRepository(habits: [habit]),
                                          permission: FakeNotificationPermission(status: .denied))
        await detail.refreshNotificationStatus()
        #expect(!detail.showsRemindersOff)
    }
}
