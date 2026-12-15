import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, day: Int = 7) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
}

private func item(_ id: String, done: Bool = false) -> String {
    #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"Task \#(id)"}],"checked":\#(done)}}"#
}

private final class HistoryClock: @unchecked Sendable {
    var now = at(10)
}

@MainActor private final class NoGate: DayGating {
    func schedule(enabled: Bool) {}
    func setBlocked(_ blocked: Bool) {}
}

/// What the calendar shows of past days' to-dos: kept as Focus reads, or fetched when a day is opened.
@MainActor struct ToDoHistoryTests {
    private let fake = notion(blocks([item("a", done: true), item("b"), item("c")]))
    private let clock = HistoryClock()
    private let file = URL.temporaryDirectory.appending(path: "history-\(UUID().uuidString)/todos.json")
    private let gate: NotionGate
    private let vault = NotionVault(store: MemorySecretStore())
    private let check: TodoGate

    init() throws {
        try vault.save(connection)
        let folder = URL.temporaryDirectory.appending(path: "history-\(UUID().uuidString)")
        check = TodoGate(
            store: TodoStateStore(url: folder.appending(path: "todo.json")), platform: NoGate(), calendar: calendar,
            clock: { [clock] in clock.now })
        gate = NotionGate(vault: vault, client: fake.client, calendar: calendar, clock: { [clock] in clock.now })
    }

    private func board() -> ToDoBoard {
        ToDoBoard(
            store: ToDoStore(url: file), notion: gate, check: check, calendar: calendar,
            clock: { [clock] in clock.now })
    }

    @Test func readingTodayKeepsItsListForTheCalendar() async {
        let board = board()
        await board.refresh()
        #expect(board.snapshot(for: "2026-12-07")?.items.map(\.id) == ["a", "b", "c"])
    }

    @Test func theKeptListsSurviveReopeningAndANewDay() async {
        let board = board()
        await board.refresh()
        clock.now = at(10, day: 8)
        board.tick()
        #expect(board.snapshot(for: "2026-12-07")?.items.count == 3)
        #expect(self.board().snapshot(for: "2026-12-07")?.items.count == 3)
    }

    @Test func theFirstReadOfANewDayUpdatesYesterdaysList() async {
        let board = board()
        await board.refresh()
        fake.replies["GET /v1/blocks/page/children?page_size=100"] = blocks([
            item("a", done: true), item("b", done: true), item("c"),
        ])
        clock.now = at(10, day: 8)
        await board.refresh(force: true)
        #expect(board.snapshot(for: "2026-12-07")?.items.map(\.done) == [true, true, false])
    }

    @Test func aDayWithNoEntryKeepsNothing() async {
        fake.byDay["2026-12-07"] = noPage
        let board = board()
        await board.refresh()
        #expect(board.snapshot(for: "2026-12-07") == nil)
    }

    @Test func anOlderDayCanBeLoadedFromNotionAndIsThenKept() async {
        let board = board()
        let result = await board.load(day: "2026-11-30")
        guard case .loaded(let page) = result else {
            Issue.record("not loaded: \(result)")
            return
        }
        #expect(page.items.count == 3)
        #expect(board.count(for: "2026-11-30") == DayCount(done: 1, total: 3))
        fake.replies = [:]
        #expect(board.snapshot(for: "2026-11-30")?.items.count == 3)
        #expect(self.board().snapshot(for: "2026-11-30")?.items.count == 3)
    }

    @Test func loadingExplainsWhyThereIsNothing() async {
        let board = board()
        fake.byDay["2026-11-29"] = noPage
        #expect(await board.load(day: "2026-11-29") == .noEntry)
        fake.replies = [:]
        #expect(await board.load(day: "2026-11-28") == .failed(.unreachable))
        gate.disconnect()
        #expect(await board.load(day: "2026-11-27") == .notConnected)
    }

    @Test func disconnectingKeepsWhatWasKeptLikeTheCounts() async {
        let board = board()
        await board.refresh()
        board.clear()
        #expect(board.snapshot(for: "2026-12-07")?.items.count == 3)
    }
}
