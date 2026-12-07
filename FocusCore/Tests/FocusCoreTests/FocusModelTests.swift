import Foundation
import Testing
@testable import FocusCore

@MainActor final class FakeNotifier: Notifying {
    private(set) var pending: [Reminder] = []
    var nudgeDelays: [TimeInterval] { pending.filter { ReminderPlan.nudgeIDs.contains($0.id) }.map(\.delay) }
    func requestPermissionIfNeeded() async {}
    func schedule(_ reminders: [Reminder]) { cancel(ids: reminders.map(\.id)); pending += reminders }
    func cancel(ids: [String]) { pending.removeAll { ids.contains($0.id) } }
}
@MainActor final class FakeOpener: AppOpening {
    var openable: Set<String> = []
    private(set) var attempts: [String] = []
    func open(_ url: URL) async -> Bool { attempts.append(url.absoluteString); return openable.contains(url.absoluteString) }
}
@MainActor final class FakeActivity: ActivityPresenting {
    private(set) var shown: ActiveSession?
    func show(_ session: ActiveSession) { shown = session }
    func end() { shown = nil }
}
@MainActor final class FakeBlocker: Blocking {
    var works = true
    private(set) var blockedUntil: Date?
    private(set) var unblockCount = 0
    private(set) var task: String?
    func block(now: Date, until end: Date, task: String?) -> Bool {
        self.task = task
        blockedUntil = works ? end : nil
        return works
    }
    func unblock() { blockedUntil = nil; unblockCount += 1 }
}
final class TestClock: @unchecked Sendable {
    var now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    func advance(_ seconds: TimeInterval) { now += seconds }
}

@MainActor @Suite struct FocusModelTests {
    let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/focus.json")
    let clock = TestClock()
    let notifier = FakeNotifier()
    let opener = FakeOpener()
    let activity = FakeActivity()
    /// Off by default, so the reminder tests describe a phone without blocking.
    let blocker: FakeBlocker = { let blocker = FakeBlocker(); blocker.works = false; return blocker }()

    func makeModel() -> FocusModel {
        FocusModel(store: FocusStore(url: url), vault: PINVault(store: MemorySecretStore(), iterations: 10),
                   notifier: notifier, opener: opener, activity: activity, blocker: blocker, clock: { [clock] in clock.now })
    }

    @Test func aSessionCarriesItsToDoToTheBlockAndTheRecord() throws {
        blocker.works = true
        let model = makeModel()
        try model.start(minutes: 20, task: "Send the proposal")
        #expect(blocker.task == "Send the proposal" && activity.shown?.task == "Send the proposal")
        clock.advance(1200)
        model.tick()
        #expect(model.completedSession?.task == "Send the proposal")
    }

    @Test func aNotionPageOpensInTheAppFirst() async {
        opener.openable = ["notion://www.notion.so/page"]
        let model = makeModel()
        await model.openNotion(URL(string: "https://www.notion.so/page"))
        #expect(opener.attempts == ["notion://www.notion.so/page"] && model.openFailureMessage == nil)
    }

    @Test func withoutAPageNotionItselfOpens() async {
        let model = makeModel()
        await model.openNotion(nil)
        #expect(opener.attempts == ["notion://"] && model.openFailureMessage == "Notion isn't installed.")
    }

    @Test func aSessionSavedBeforeToDosStillLoads() throws {
        let old = #"{"active":{"id":"00000000-0000-0000-0000-000000000001","startedAt":800000000,"endsAt":800001200,"plannedMinutes":20},"onboarded":true}"#
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(old.utf8).write(to: url)
        let model = makeModel()
        #expect(model.session?.plannedMinutes == 20 && model.session?.task == nil)
    }

    @Test func startingSchedulesTheCompletionNoticeAndShowsTheActivity() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        #expect(notifier.pending.map(\.id) == ["focus.complete"])
        #expect(activity.shown == model.session && model.remaining == 1200)
    }

    @Test func startingTwiceKeepsOneSession() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        let first = model.session
        #expect(throws: SessionError.alreadyRunning) { try model.start(minutes: 5) }
        #expect(model.session == first && notifier.pending.count == 1)
    }

    @Test func leavingSchedulesReminders() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        model.enteredBackground(hasActiveCall: false)
        #expect(notifier.nudgeDelays == [20, 120, 420, 720, 1020])
    }

    @Test func leavingWithoutASessionSchedulesNothing() {
        makeModel().enteredBackground(hasActiveCall: false)
        #expect(notifier.pending.isEmpty)
    }

    @Test func leavingThroughAButtonStaysQuietUntilTheUserReturns() async throws {
        let model = makeModel()
        try model.start(minutes: 20)
        opener.openable = ["whatsapp://"]
        await model.open(.whatsApp)
        model.enteredBackground(hasActiveCall: false)
        #expect(notifier.nudgeDelays.isEmpty)
        model.becameActive()
        model.enteredBackground(hasActiveCall: false)
        #expect(!notifier.nudgeDelays.isEmpty)
    }

    @Test func failedOpenShowsAMessageAndStillRemindsOnNextExit() async throws {
        let model = makeModel()
        try model.start(minutes: 20)
        await model.open(.spotify)
        #expect(model.openFailureMessage == "Spotify isn't installed.")
        model.enteredBackground(hasActiveCall: false)
        #expect(!notifier.nudgeDelays.isEmpty)
    }

    @Test func callingFromFocusStaysQuiet() async throws {
        let model = makeModel()
        try model.start(minutes: 20)
        opener.openable = ["tel:12345"]
        await model.call("123 45")
        model.enteredBackground(hasActiveCall: false)
        #expect(opener.attempts == ["tel:12345"] && notifier.nudgeDelays.isEmpty)
    }

    @Test func aFailedCallShowsAMessage() async {
        let model = makeModel()
        await model.call("123")
        #expect(model.openFailureMessage == "The call couldn't be started.")
    }

    @Test func aCallKeepsItQuiet() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        model.enteredBackground(hasActiveCall: true)
        #expect(notifier.nudgeDelays.isEmpty)
    }

    @Test func lockingCancelsReminders() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        model.enteredBackground(hasActiveCall: false)
        model.deviceLocked()
        #expect(notifier.nudgeDelays.isEmpty && notifier.pending.map(\.id) == ["focus.complete"])
    }

    @Test func quittingEarlyCancelsEverything() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        model.enteredBackground(hasActiveCall: false)
        try model.quitEarly()
        #expect(notifier.pending.isEmpty && activity.shown == nil && model.session == nil)
        #expect(model.data.history.map(\.outcome) == [.quitEarly])
    }

    @Test func timeUpRecordsOneCompletion() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        clock.advance(1201)
        model.tick(); model.tick()
        #expect(model.data.history.count == 1 && model.completedSession?.outcome == .completed)
        #expect(activity.shown == nil && notifier.nudgeDelays.isEmpty)
        model.acknowledgeCompletion()
        #expect(model.completedSession == nil)
    }

    @Test func aSessionThatEndedWhileClosedIsRecordedOnLaunch() throws {
        try makeModel().start(minutes: 1)
        clock.advance(3600)
        let relaunched = makeModel()
        #expect(relaunched.session == nil && relaunched.completedSession?.plannedMinutes == 1)
        #expect(makeModel().data.history.count == 1)
    }

    /// After a restart, before the first unlock, iOS cannot read the app's files.
    @Test func aFileThatCannotBeReadAtLaunchIsNeverOverwritten() throws {
        try makeModel().start(minutes: 20)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: url.path)
        let model = makeModel()
        #expect(!model.isLoaded)
        model.finishOnboarding()
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
        #expect(FocusStore(url: url).load().active != nil)
        model.becameActive()
        #expect(model.isLoaded && model.session != nil && activity.shown == model.session)
    }

    @Test func startingBlocksUntilTheEnd() throws {
        blocker.works = true
        let model = makeModel()
        try model.start(minutes: 20)
        #expect(blocker.blockedUntil == model.session?.endsAt && model.isBlocking)
    }

    @Test func quittingEarlyUnblocks() throws {
        blocker.works = true
        let model = makeModel()
        try model.start(minutes: 20)
        try model.quitEarly()
        #expect(blocker.blockedUntil == nil && !model.isBlocking)
    }

    @Test func completingUnblocks() throws {
        blocker.works = true
        let model = makeModel()
        try model.start(minutes: 20)
        clock.advance(1201)
        model.tick()
        #expect(blocker.blockedUntil == nil && !model.isBlocking)
    }

    @Test func noRemindersWhileBlocking() throws {
        blocker.works = true
        let model = makeModel()
        try model.start(minutes: 20)
        model.enteredBackground(hasActiveCall: false)
        #expect(notifier.nudgeDelays.isEmpty && notifier.pending.map(\.id) == ["focus.complete"])
    }

    @Test func remindersWhenBlockingFails() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        model.enteredBackground(hasActiveCall: false)
        #expect(!model.isBlocking && notifier.nudgeDelays == [20, 120, 420, 720, 1020])
    }

    @Test func returningReappliesTheBlock() throws {
        let model = makeModel()
        try model.start(minutes: 20)
        blocker.works = true  // access granted while the session runs
        model.becameActive()
        #expect(blocker.blockedUntil == model.session?.endsAt && model.isBlocking)
    }

    @Test func returningAfterAccessIsTurnedOffGoesBackToReminders() throws {
        blocker.works = true
        let model = makeModel()
        try model.start(minutes: 20)
        blocker.works = false
        model.becameActive()
        model.enteredBackground(hasActiveCall: false)
        #expect(!model.isBlocking && !notifier.nudgeDelays.isEmpty)
    }

    @Test func returningWithNoSessionUnblocks() {
        let model = makeModel()
        model.becameActive()
        #expect(blocker.unblockCount == 1)
    }

    @Test func anUnreadableFileNeverUnblocks() throws {
        try makeModel().start(minutes: 20)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: url.path)
        let before = blocker.unblockCount
        let model = makeModel()
        model.tick()
        model.becameActive()
        #expect(!model.isLoaded && blocker.unblockCount == before)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
    }

    @Test func noFileYetCountsAsLoaded() {
        #expect(makeModel().isLoaded)
    }
}
