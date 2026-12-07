import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 7) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func temporaryFile(_ name: String) -> URL {
    URL.temporaryDirectory.appending(path: "board-\(UUID().uuidString)/\(name)")
}

private func item(_ id: String, done: Bool = false, struck: Bool = false) -> String {
    #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"Task \#(id)","annotations":{"strikethrough":\#(struck)}}],"checked":\#(done)}}"#
}

private final class Zone: @unchecked Sendable {
    var calendar: Calendar
    init(_ calendar: Calendar) { self.calendar = calendar }
}

private final class BoardClock: @unchecked Sendable {
    var now = at(10)
}

@MainActor private final class NoDayGate: DayGating {
    func schedule(enabled: Bool) {}
    func setBlocked(_ blocked: Bool) {}
}

@MainActor struct ToDoBoardTests {
    private let fake = notion(blocks([item("a", done: true), item("b"), item("c")]))
    private let clock = BoardClock()
    private let boardFile = temporaryFile("todos.json")
    private let checkStore = TodoStateStore(url: temporaryFile("todo.json"))
    private let check: TodoGate
    private let gate: NotionGate

    init() throws {
        let vault = NotionVault(store: MemorySecretStore())
        try vault.save(connection)
        check = TodoGate(store: checkStore, platform: NoDayGate(), calendar: calendar, clock: { [clock] in clock.now })
        gate = NotionGate(vault: vault, client: fake.client, calendar: calendar, clock: { [clock] in clock.now })
        check.refresh()
    }

    private func board() -> ToDoBoard {
        ToDoBoard(
            store: ToDoStore(url: boardFile), notion: gate, check: check, calendar: calendar,
            clock: { [clock] in clock.now })
    }

    @Test func aWrittenDayUnblocksTodayAndTomorrow() async throws {
        let board = board()
        await board.refresh()
        #expect(!check.isPending)
        #expect(try checkStore.read().confirmedDays == ["2026-12-07", "2026-12-08"])
        #expect(board.todos.map(\.id) == ["a", "b", "c"])
        #expect(board.tomorrowPlanned && board.plannedAt == at(10) && board.readAt == at(10))
        #expect(board.count(for: "2026-12-07") == DayCount(done: 1, total: 3))
    }

    @Test func anUnwrittenTomorrowIsNotUnblocked() async throws {
        let board = board()
        await board.refresh()
        fake.byDay["2026-12-08"] = noPage
        await board.refresh(force: true)
        #expect(!board.tomorrowPlanned)
        #expect(try checkStore.read().confirmedDays == ["2026-12-07"])
    }

    @Test func offlineKeepsTheListAndChangesNoDay() async throws {
        let board = board()
        await board.refresh()
        let days = try checkStore.read().confirmedDays
        let list = board.todos
        fake.replies = [:]
        clock.now = at(11)
        await board.refresh(force: true)
        #expect(board.todos == list && board.problem == .unreachable && board.readAt == at(10))
        #expect(try checkStore.read().confirmedDays == days)
    }

    @Test func yesterdaysListIsNeverTodays() async {
        let board = board()
        await board.refresh()
        clock.now = at(0, 1, day: 8)
        board.tick()
        #expect(board.todos.isEmpty && board.next == nil && board.plannedAt == nil && board.readAt == nil)
        let reopened = self.board()
        #expect(reopened.todos.isEmpty)
    }

    @Test func marksFollowTheCurrentPage() async throws {
        let board = board()
        await board.refresh()
        board.setPriority(.p1, for: "b")
        board.setEstimate(30, for: "b")
        board.choose("b")
        #expect(board.next?.id == "b" && board.next?.priority == .p1 && board.estimate(for: "b") == 30)
        fake.replies["GET /v1/blocks/page/children?page_size=100"] = blocks([item("a", done: true), item("c")])
        await board.refresh(force: true)
        #expect(board.next?.id == "c")
        let saved = try ToDoStore(url: boardFile).read()
        #expect(saved.marks["b"] == nil && saved.estimates["b"] == nil && saved.chosen == nil)
    }

    @Test func choicesSurviveReopening() async {
        let first = board()
        await first.refresh()
        first.setPriority(.p2, for: "c")
        let second = board()
        #expect(second.todos.first { $0.id == "c" }?.priority == .p2)
        #expect(second.tomorrowPlanned)
    }

    @Test func readsAreNotRepeatedWithinHalfAMinute() async {
        let board = board()
        await board.refresh()
        let asked = fake.requests.count
        await board.refresh()
        #expect(fake.requests.count == asked)
        await board.refresh(force: true)
        #expect(fake.requests.count > asked)
    }

    @Test func aDamagedFileIsLeftAlone() async throws {
        try ToDoStore(url: boardFile).save(ToDoData())
        try Data("nonsense".utf8).write(to: boardFile)
        let board = board()
        await board.refresh()
        #expect(try Data(contentsOf: boardFile) == Data("nonsense".utf8))
    }

    @Test func toDosAddedAndStruckDuringTheDayShowAtTheNextRead() async {
        fake.replies["GET /v1/blocks/page/children?page_size=100"] = blocks([item("b"), item("c")])
        let board = board()
        await board.refresh()
        fake.replies["GET /v1/blocks/page/children?page_size=100"] =
            blocks([item("b", struck: true), item("c"), item("d")])
        await board.refresh(force: true)
        #expect(board.todos.map(\.id) == ["b", "c", "d"])
        #expect(board.todos[0].dropped && board.next?.id == "c")
        #expect(board.count(for: "2026-12-07") == DayCount(done: 0, total: 2))
    }

    @Test func noTaskLastsOnlyForThatDay() async {
        let board = board()
        await board.refresh()
        board.choose("")
        #expect(board.next == nil)
        clock.now = at(10, day: 8)
        await board.refresh(force: true)
        #expect(board.next?.id == "b")
    }

    @Test func aNewTimeZoneNeverShowsAnotherDatesList() async {
        let zone = Zone(calendar)
        let board = ToDoBoard(
            store: ToDoStore(url: boardFile), notion: gate, check: check, calendar: zone.calendar,
            clock: { [clock] in clock.now })
        await board.refresh()
        #expect(!board.todos.isEmpty)
        // 10:00 on the 7th in India is still the 6th in Los Angeles.
        zone.calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        board.tick()
        #expect(board.todos.isEmpty)
    }

    @Test func withoutNotionThereIsNothingToShow() async {
        gate.disconnect()
        let board = board()
        await board.refresh()
        #expect(board.todos.isEmpty && board.problem == nil && fake.requests.isEmpty)
    }
}
