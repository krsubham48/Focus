import Foundation
import Observation

/// The app's state and what happens to it. Screens read it and call it.
@MainActor
@Observable
public final class FocusModel {
    public private(set) var data: FocusData
    public private(set) var now: Date
    /// False while the saved file cannot be read. Nothing is saved until it can.
    public private(set) var isLoaded = false
    /// True while other apps are blocked. Without it, reminders do the job.
    public private(set) var isBlocking = false
    public var openFailureMessage: String?
    public let vault: PINVault

    @ObservationIgnored private var leavingForQuickApp = false
    @ObservationIgnored private let store: FocusStore
    @ObservationIgnored private let notifier: any Notifying
    @ObservationIgnored private let opener: any AppOpening
    @ObservationIgnored private let activity: any ActivityPresenting
    @ObservationIgnored private let blocker: any Blocking
    @ObservationIgnored private let secondsPerMinute: TimeInterval
    @ObservationIgnored private let clock: @Sendable () -> Date

    public init(
        store: FocusStore, vault: PINVault, notifier: any Notifying, opener: any AppOpening,
        activity: any ActivityPresenting, blocker: any Blocking, secondsPerMinute: TimeInterval = 60,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        self.vault = vault
        self.notifier = notifier
        self.opener = opener
        self.activity = activity
        self.blocker = blocker
        self.secondsPerMinute = secondsPerMinute
        self.clock = clock
        data = FocusData()
        now = clock()
        loadIfNeeded()
    }

    public var session: ActiveSession? { data.active }

    public var remaining: TimeInterval {
        data.active.map { max(0, $0.endsAt.timeIntervalSince(now)) } ?? 0
    }

    /// The completed session still waiting for its "Done" screen.
    public var completedSession: SessionRecord? {
        data.unseenCompletion.flatMap { id in data.history.last { $0.id == id } }
    }

    public func requestReminderPermission() async {
        await notifier.requestPermissionIfNeeded()
    }

    public func start(minutes: Int, task: String? = nil) throws {
        tick()
        let session = try data.start(minutes: minutes, task: task, now: now, secondsPerMinute: secondsPerMinute)
        leavingForQuickApp = false
        save()
        notifier.cancel(ids: ReminderPlan.nudgeIDs + [ReminderPlan.completionID])
        notifier.schedule([ReminderPlan.completion(minutes: minutes, delay: session.endsAt.timeIntervalSince(now))])
        activity.show(session)
        isBlocking = blocker.block(now: now, until: session.endsAt, task: session.task)
    }

    public func tick() {
        now = clock()
        loadIfNeeded()
        // Only assign when a session actually ends, so screens are not redrawn for nothing.
        guard let session = data.active, now >= session.endsAt else { return }
        data.settle(now: now)
        sessionCompleted()
    }

    public func quitEarly() throws {
        now = clock()
        let record = try data.quitEarly(now: now)
        guard record.outcome == .quitEarly else { return sessionCompleted() }
        save()
        notifier.cancel(ids: ReminderPlan.nudgeIDs + [ReminderPlan.completionID])
        activity.end()
        unblock()
    }

    public func becameActive() {
        tick()
        // Without the file, an empty state must not end a countdown that may still be running.
        guard isLoaded else { return }
        leavingForQuickApp = false
        notifier.cancel(ids: ReminderPlan.nudgeIDs)
        if let session {
            activity.show(session)
            // Again each time: access may have been granted or turned off meanwhile.
            isBlocking = blocker.block(now: now, until: session.endsAt, task: session.task)
        } else {
            activity.end()
            unblock()
        }
    }

    public func enteredBackground(hasActiveCall: Bool) {
        tick()
        // A blocked phone needs no "come back" reminders.
        guard session != nil, !isBlocking else { return }
        let departure: Departure = leavingForQuickApp ? .quickApp : hasActiveCall ? .activeCall : .elsewhere
        let nudges = ReminderPlan.nudges(leaving: departure, remaining: remaining)
        if !nudges.isEmpty { notifier.schedule(nudges) }
    }

    public func deviceLocked() {
        notifier.cancel(ids: ReminderPlan.nudgeIDs)
    }

    public func open(_ app: QuickApp) async {
        // Set before the first await: iOS can background the app during the open.
        leavingForQuickApp = true
        openFailureMessage = nil
        for url in app.urls {
            if await opener.open(url) { return }
        }
        leavingForQuickApp = false
        openFailureMessage = app.failureMessage
    }

    /// A page in the Notion app, falling back to its web link and then the app itself.
    public func openNotion(_ page: URL?) async {
        leavingForQuickApp = true
        openFailureMessage = nil
        var links: [URL] = []
        if let page {
            let inApp = URL(string: page.absoluteString.replacingOccurrences(of: "https://", with: "notion://"))
            links = [inApp, page].compactMap { $0 }
        }
        for url in links + QuickApp.notion.urls {
            if await opener.open(url) { return }
        }
        leavingForQuickApp = false
        openFailureMessage = QuickApp.notion.failureMessage
    }

    /// A call started from the dialer in Focus. Leaving for it is expected, so no reminders.
    public func call(_ number: String) async {
        guard let url = Dialer.url(for: number) else { return }
        leavingForQuickApp = true
        openFailureMessage = nil
        if await opener.open(url) { return }
        leavingForQuickApp = false
        openFailureMessage = "The call couldn't be started."
    }

    public func finishOnboarding() {
        data.onboarded = true
        save()
    }

    public func acknowledgeCompletion() {
        data.unseenCompletion = nil
        save()
    }

    /// The completion notice stays scheduled: it is how the user hears the time is up.
    private func sessionCompleted() {
        save()
        notifier.cancel(ids: ReminderPlan.nudgeIDs)
        activity.end()
        unblock()
    }

    private func unblock() {
        blocker.unblock()
        isBlocking = false
    }

    private func loadIfNeeded() {
        guard !isLoaded, let saved = try? store.read() else { return }
        data = saved
        isLoaded = true
        // A session may have ended while the app was closed.
        if data.settle(now: now) != nil { sessionCompleted() }
    }

    private func save() {
        guard isLoaded else { return }
        try? store.save(data)
    }
}
