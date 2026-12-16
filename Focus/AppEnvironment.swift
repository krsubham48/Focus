import FocusCore
import Foundation

enum AppTab: String {
    case today, todos, journey, settings
}

/// Builds the one model and the services it needs.
@MainActor
enum AppEnvironment {
    static let model = makeModel()
    static let watcher = DeviceWatcher()
    static let screenTime = ScreenTimeBlocker()
    static let blockingSetup: any BlockingSetup = makeBlockingSetup()

    static let todo = makeTodoGate()

    private static func makeTodoGate() -> TodoGate {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FOCUS_UITEST"] == "1" {
            let store = TodoStateStore(url: URL.temporaryDirectory.appending(path: "todo-uitest.json"))
            try? FileManager.default.removeItem(at: store.url)
            return TodoGate(store: store, platform: StandInDayGate())
        }
        #endif
        // The shared folder is missing only if the app is signed wrongly; then nothing blocks anyway.
        let url = AppGroup.todoURL ?? URL.applicationSupportDirectory.appending(path: "todo.json")
        return TodoGate(store: TodoStateStore(url: url), platform: ScreenTimeDayGate())
    }

    static let gratitude = makeGratitudeGate()

    private static func makeGratitudeGate() -> GratitudeGate {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            let store = GratitudeStateStore(url: URL.temporaryDirectory.appending(path: "gratitude-uitest.json"))
            try? FileManager.default.removeItem(at: store.url)
            // A word list stands in for the spell-checker, which the Simulator may not have.
            let gate = GratitudeGate(
                store: store, platform: StandInDayGate(),
                spelling: { word, _ in !word.lowercased().hasPrefix("zz") }, language: "en")
            if environment["FOCUS_UITEST_GRATITUDE"] == "on" { gate.setEnabled(true) }
            return gate
        }
        #endif
        let url = AppGroup.gratitudeURL ?? URL.applicationSupportDirectory.appending(path: "gratitude.json")
        return GratitudeGate(
            store: GratitudeStateStore(url: url), platform: ScreenTimeGratitudeGate(),
            spelling: DeviceSpelling.check, language: DeviceSpelling.phoneLanguage)
    }

    static let stretch = makeStretchGate()

    private static func makeStretchGate() -> StretchGate {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            let store = StretchStateStore(url: URL.temporaryDirectory.appending(path: "stretch-uitest.json"))
            try? FileManager.default.removeItem(at: store.url)
            let gate = StretchGate(store: store)
            // Off unless a test asks, so the card does not move the other screens.
            if environment["FOCUS_UITEST_STRETCH"] != "on" { gate.setEnabled(false) }
            return gate
        }
        #endif
        return StretchGate(store: StretchStateStore(url: URL.applicationSupportDirectory.appending(path: "stretch.json")))
    }

    static let habit = makeHabitGate()

    private static func makeHabitGate() -> HabitGate {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FOCUS_UITEST"] == "1" {
            let store = HabitStateStore(url: URL.temporaryDirectory.appending(path: "habit-uitest.json"))
            try? FileManager.default.removeItem(at: store.url)
            return HabitGate(store: store)
        }
        #endif
        return HabitGate(store: HabitStateStore(url: URL.applicationSupportDirectory.appending(path: "habit.json")))
    }

    static let week = makeWeekGate()

    private static func makeWeekGate() -> WeekReviewGate {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            let store = WeekReviewStore(url: URL.temporaryDirectory.appending(path: "week-uitest.json"))
            try? FileManager.default.removeItem(at: store.url)
            // "due" pretends it is the most recent Sunday evening.
            let sunday = Calendar.current.nextDate(
                after: Date(), matching: DateComponents(hour: 19, weekday: 1), matchingPolicy: .nextTime,
                direction: .backward)
            if environment["FOCUS_UITEST_WEEK"] == "due", let sunday { return WeekReviewGate(store: store, clock: { sunday }) }
            return WeekReviewGate(store: store)
        }
        #endif
        return WeekReviewGate(store: WeekReviewStore(url: URL.applicationSupportDirectory.appending(path: "week.json")))
    }

    static let breaks = BreakTimer(notifier: makeNotifier())

    static let review = makeReviewGate()

    private static func makeReviewGate() -> ReviewGate {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            let store = ReviewStateStore(url: URL.temporaryDirectory.appending(path: "review-uitest.json"))
            try? FileManager.default.removeItem(at: store.url)
            // "due" puts every review in the first minutes of the day, so one is already waiting.
            let times = environment["FOCUS_UITEST_REVIEW"] == "due" ? [1, 2, 3] : [23 * 60 + 40, 23 * 60 + 45, 23 * 60 + 50]
            let gate = ReviewGate(store: store, platform: StandInReview(), choose: { times })
            if environment["FOCUS_UITEST_REVIEW"] != nil { gate.setEnabled(true) }
            return gate
        }
        #endif
        let url = AppGroup.reviewURL ?? URL.applicationSupportDirectory.appending(path: "review.json")
        return ReviewGate(store: ReviewStateStore(url: url), platform: reviewScreenTime)
    }

    /// How many review timers iOS holds, for the status screen.
    static var reviewTimers: Int { reviewScreenTime.timerCount }
    private static let reviewScreenTime = ScreenTimeReviewGate()

    static let notion = makeNotionGate()

    private static func makeNotionGate() -> NotionGate {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            let mode = environment["FOCUS_UITEST_NOTION"]
            let vault = NotionVault(store: MemorySecretStore())
            if let mode, mode != "new" {
                try? vault.save(NotionConnection(key: "test-key", databaseID: String(repeating: "0", count: 32)))
            }
            return NotionGate(vault: vault, client: .standIn(mode))
        }
        #endif
        let keychain = KeychainStore(account: "notion", access: .afterFirstUnlock)
        keychain.applyAccess()
        return NotionGate(vault: NotionVault(store: keychain), client: .live)
    }

    static let board = makeBoard()

    private static func makeBoard() -> ToDoBoard {
        var url = URL.applicationSupportDirectory.appending(path: "todos.json")
        #if DEBUG
        if ProcessInfo.processInfo.environment["FOCUS_UITEST"] == "1" {
            url = URL.temporaryDirectory.appending(path: "todos-uitest.json")
            try? FileManager.default.removeItem(at: url)
        }
        #endif
        return ToDoBoard(store: ToDoStore(url: url), notion: notion, check: todo)
    }

    static let planner = DayPlanner(
        model: model, board: board, check: todo, gratitude: gratitude, stretch: stretch, habit: habit,
        review: review, week: week, notifier: makeNotifier())

    private static func makeNotifier() -> any Notifying {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FOCUS_UITEST"] == "1" { return SilentPlatform() }
        #endif
        return UserNotifier()
    }

    private static func makeBlockingSetup() -> any BlockingSetup {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            return StandInSetup(environment["FOCUS_UITEST_BLOCKING"])
        }
        #endif
        return screenTime
    }

    /// The hour of the day. Screen tests set it, so they do not depend on when they run.
    static var hour: Int {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["FOCUS_UITEST"] == "1" {
            return environment["FOCUS_UITEST_HOUR"].flatMap(Int.init) ?? 10
        }
        #endif
        return Calendar.current.component(.hour, from: .now)
    }

    /// The tab on screen, so a change of look does not send the user back to Today.
    static var currentTab: AppTab?

    static var initialTab: AppTab {
        if let currentTab { return currentTab }
        #if DEBUG
        if let screen = ProcessInfo.processInfo.environment["FOCUS_UITEST_SCREEN"], let tab = AppTab(rawValue: screen) {
            return tab
        }
        #endif
        return .today
    }

    private static func makeModel() -> FocusModel {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FOCUS_UITEST"] == "1" { return makeTestModel() }
        #endif
        return FocusModel(
            store: .standard, vault: PINVault(store: KeychainStore()),
            notifier: UserNotifier(), opener: URLOpener(), activity: LiveActivityController(),
            blocker: screenTime)
    }

    #if DEBUG
    /// A throwaway model for UI tests and screenshots, set up from the launch environment.
    private static func makeTestModel() -> FocusModel {
        let environment = ProcessInfo.processInfo.environment
        let screen = environment["FOCUS_UITEST_SCREEN"]
        let store = FocusStore(url: URL.temporaryDirectory.appending(path: "focus-uitest.json"))
        try? FileManager.default.removeItem(at: store.url)
        let vault = PINVault(store: MemorySecretStore())
        if environment["FOCUS_UITEST_STATE"] == "ready" {
            var data = FocusData()
            data.onboarded = true
            if screen == "progress" { data.history = sampleHistory() }
            try? store.save(data)
            try? vault.set("1234567890")
        }
        let silent = SilentPlatform()
        let model = FocusModel(
            store: store, vault: vault, notifier: silent, opener: silent, activity: silent, blocker: silent,
            secondsPerMinute: environment["FOCUS_SECONDS_PER_MINUTE"].flatMap(Double.init) ?? 60)
        if screen == "countdown" { try? model.start(minutes: 20) }
        return model
    }

    private static func sampleHistory() -> [SessionRecord] {
        let plan: [(daysAgo: Int, minutes: Int, outcome: SessionOutcome)] = [
            (0, 20, .completed), (0, 30, .completed), (1, 60, .completed),
            (1, 10, .quitEarly), (2, 20, .completed), (3, 5, .completed),
        ]
        return plan.map { item in
            let start = Date.now.addingTimeInterval(-Double(item.daysAgo) * 86_400)
            return SessionRecord(
                id: UUID(), startedAt: start, endedAt: start.addingTimeInterval(Double(item.minutes) * 60),
                plannedMinutes: item.minutes, outcome: item.outcome)
        }
    }
    #endif
}
