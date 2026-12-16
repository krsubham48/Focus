import Foundation

/// What a reminder's button starts.
public struct ReminderAction: Equatable, Sendable {
    public let minutes: Int
    public let task: String

    public init(minutes: Int, task: String) {
        self.minutes = minutes
        self.task = task
    }
}

/// What is known when the day's reminders are planned: as of the last read of Notion.
public struct DayReminderInput: Equatable, Sendable {
    public var now: Date
    /// Minutes after midnight: start the top to-do, check on the important ones, plan tomorrow.
    public var times: [Int]
    public var checkOn: Bool
    public var todayPending: Bool
    public var connected: Bool
    public var anyDone: Bool
    public var sessionToday: Bool
    public var tomorrowPlanned: Bool
    /// Open to-dos, the next one first.
    public var open: [String]
    /// The open P1 and P2 ones.
    public var important: [String]
    public var topMinutes: Int
    /// The end of a running session, which is not interrupted.
    public var sessionEnd: Date?
    /// The gratitude check is on, and nothing is written for today.
    public var gratitudeOn = false
    public var gratitudePending = false
    /// The stretch is on; pending means it is neither done nor skipped today.
    public var stretchOn = false
    public var stretchPending = false
    /// Today's stretch, for the morning reminder.
    public var stretchText: String?
    /// The habit being changed, and whether today is still to be answered.
    public var habitText: String?
    public var habitPending = false
    /// Yesterday's habit day was missed or forgotten.
    public var habitMissedYesterday = false
    /// When the random to-do reviews begin, today and the next days.
    public var reviewMoments: [Date] = []
    /// The Sunday evening look back at the week.
    public var weekOn = false

    public init(
        now: Date, times: [Int], checkOn: Bool, todayPending: Bool, connected: Bool, anyDone: Bool,
        sessionToday: Bool, tomorrowPlanned: Bool, open: [String], important: [String], topMinutes: Int,
        sessionEnd: Date?
    ) {
        self.now = now
        self.times = times
        self.checkOn = checkOn
        self.todayPending = todayPending
        self.connected = connected
        self.anyDone = anyDone
        self.sessionToday = sessionToday
        self.tomorrowPlanned = tomorrowPlanned
        self.open = open
        self.important = important
        self.topMinutes = topMinutes
        self.sessionEnd = sessionEnd
    }
}

/// At most one of each a day, and only when there is still something to say.
public enum DayReminders {
    public static let ids = ["focus.day.plan", "focus.day.start", "focus.day.check", "focus.day.tomorrow"]
    public static let gratitudeIds = ["focus.day.gratitude.early", "focus.day.gratitude.late"]
    /// Half past nine and half past eleven: noon is when the block starts.
    private static let gratitudeTimes = [9 * 60 + 30, 11 * 60 + 30]
    public static let stretchIds = ["focus.day.stretch.morning", "focus.day.stretch.evening"]
    public static let habitId = "focus.day.habit"
    public static let weekId = "focus.day.week"
    public static let reviewIds = (0..<(3 * (ReviewRules.daysAhead + 1))).map { "focus.review.\($0)" }
    private static let stretchTimes = [9 * 60 + 15, 19 * 60]
    private static let habitTime = 20 * 60
    private static let morning = 9 * 60

    private static let stretchFallback = "Something small and a little uncomfortable is waiting."

    public static func plan(_ input: DayReminderInput, calendar: Calendar) -> [Reminder] {
        var reminders: [Reminder] = []
        func time(_ minutes: Int, daysAhead: Int = 0) -> Date? {
            calendar.date(byAdding: .day, value: daysAhead, to: input.now).flatMap {
                calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: $0)
            }
        }
        func add(_ id: String, at date: Date?, _ title: String, _ body: String, action: ReminderAction? = nil) {
            guard let date, date > input.now, date > input.sessionEnd ?? input.now else { return }
            reminders.append(
                Reminder(id: id, delay: date.timeIntervalSince(input.now), title: title, body: body, action: action))
        }

        if input.checkOn {
            let body = input.connected
                ? "Only essentials work until today has a to-do."
                : "Only essentials work until you confirm your to-dos."
            if input.todayPending, let today = time(morning), today > input.now {
                add(ids[0], at: today, "Plan your day", body)
            } else if !input.tomorrowPlanned {
                add(ids[0], at: time(morning, daysAhead: 1), "Plan your day", body)
            }
        }
        if input.gratitudeOn {
            let messages = [
                ("One line of gratitude?", "Write one thing you're grateful for today."),
                ("Noon is close", "One line of gratitude keeps your apps open."),
            ]
            for (index, minutes) in gratitudeTimes.enumerated() {
                // A time that has passed, or an entry already written, is for tomorrow.
                let today = input.gratitudePending ? time(minutes) : nil
                let date = today.flatMap { $0 > input.now ? $0 : nil } ?? time(minutes, daysAhead: 1)
                add(gratitudeIds[index], at: date, messages[index].0, messages[index].1)
            }
        }
        if input.stretchOn {
            for (index, minutes) in stretchTimes.enumerated() {
                let today = input.stretchPending ? time(minutes) : nil
                let isToday = today.map { $0 > input.now } ?? false
                let date = isToday ? today : time(minutes, daysAhead: 1)
                if index == 0 {
                    add(
                        stretchIds[0], at: date, "Today's stretch",
                        isToday ? input.stretchText ?? Self.stretchFallback : Self.stretchFallback)
                } else {
                    add(stretchIds[1], at: date, "There's still time for today's stretch", "One small uncomfortable thing.")
                }
            }
        }
        if let habit = input.habitText {
            let today = input.habitPending ? time(habitTime) : nil
            let date = today.flatMap { $0 > input.now ? $0 : nil } ?? time(habitTime, daysAhead: 1)
            add(habitId, at: date, input.habitMissedYesterday ? "Never miss twice" : "Did you keep it today?", habit)
        }
        if input.weekOn {
            add(
                weekId, at: WeekReviewRules.nextReminder(after: input.now, calendar: calendar), "Look back at your week",
                "A fresh start: see how the week went and set one intention.")
        }
        // A running session does not hide these: the block begins whatever is open.
        for (index, moment) in input.reviewMoments.filter({ $0 > input.now }).sorted().prefix(reviewIds.count).enumerated() {
            reminders.append(
                Reminder(
                    id: reviewIds[index], delay: moment.timeIntervalSince(input.now), title: "Time to review your to-dos",
                    body: "Open today's page in Focus. Only essential apps work until you have.", action: nil))
        }
        guard input.connected, input.times.count == 3 else { return reminders }
        if !input.anyDone, !input.sessionToday, let top = input.open.first {
            add(
                ids[1], at: time(input.times[0]), "Start with your top to-do",
                "\(top), about \(FocusText.minutes(input.topMinutes)).",
                action: ReminderAction(minutes: input.topMinutes, task: top))
        }
        if !input.important.isEmpty {
            let count = input.important.count
            add(
                ids[2], at: time(input.times[1]),
                count == 1 ? "1 important to-do still open" : "\(count) important to-dos still open",
                input.important.joined(separator: ", ") + ".")
        }
        if !input.tomorrowPlanned {
            add(
                ids[3], at: time(input.times[2]), "Plan tomorrow",
                input.checkOn
                    ? "Write tomorrow's to-dos and 9am passes without a block."
                    : "Write tomorrow's to-dos tonight.")
        }
        return reminders
    }

    /// A button on yesterday's reminder starts nothing.
    public static func mayStart(deliveredAt: Date, now: Date, calendar: Calendar) -> Bool {
        calendar.isDate(deliveredAt, inSameDayAs: now)
    }
}
