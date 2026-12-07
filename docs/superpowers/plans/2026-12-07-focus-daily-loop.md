# Focus daily loop Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Opening Focus at any hour shows the one thing to do next: plan, sort, focus, wrap up.

**Architecture:** All rules and state go in `FocusCore` behind plain types, tested with fakes. A `ToDoBoard` reads Notion through the existing `NotionClient`, keeps the last list on the phone, and tells `TodoGate` which days are planned. Screens only read the board and call it.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, XCTest UI tests, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-07-focus-daily-loop-design.md`

**Execution:** native, in this session; one fresh review of the whole change at the end. At the end of each stage, install on the iPhone (`scripts/install_on_phone.sh`) and say what to try.

## Global Constraints

- iOS 26.5 or later, Swift 6, no third-party libraries.
- The only network use is `NotionClient` to `api.notion.com`. Notion is only read.
- Public repository: never commit a team ID, device identifier or name, email address or access key.
- Lengths stay 1, 5, 10, 20, 30, 60 minutes and custom, up to 2 hours.
- The Done screen has no buttons. Turning the check off or disconnecting Notion takes the PIN.
- The two allowed-apps buttons keep red text.
- One filled button per screen. Start is always reachable from Today.
- Days are written `yyyy-MM-dd` in the Gregorian calendar, in the phone's time zone.
- To-dos are added through the day and never deleted. Struck through means not needed; ending in "?" means it needs clarity. Priority can be changed at any time.
- Commit after each task, ending with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Do not push.

**Commands:** logic `cd FocusCore && swift test` (expect `Test run with N tests … passed`); build `scripts/test.sh` (expect `Build Succeeded`); screens `scripts/ui_test.sh [testName]` (expect `Test Succeeded`).

## Review Focus

1. A day page with columns, toggles or over 100 blocks: every to-do appears once, under the right heading (Task 1).
2. Offline, rate-limited or a revoked key mid-day: the last list stays and no day gains or loses its unblock (Task 4).
3. Midnight or a time-zone change with the app open: yesterday's list never shows or counts as today's (Task 4).
4. A to-do edited, struck through or given a "?" after it was prioritised or chosen: Next up and priorities follow the current page (Tasks 2 and 4).
5. A reminder action tapped while a session runs: nothing starts twice (Task 10).

---

## Stage 1

### Task 1: Read a day's to-dos

**Files:**
- Create: `FocusCore/Sources/FocusCore/DayPage.swift`
- Create: `FocusCore/Tests/FocusCoreTests/NotionFakes.swift` (move `FakeNotion` and its helpers here, not private)
- Modify: `FocusCore/Sources/FocusCore/Notion.swift`
- Test: `FocusCore/Tests/FocusCoreTests/NotionTests.swift`

**Interfaces:**
- Produces:
  - `struct ToDoItem: Codable, Equatable, Identifiable, Sendable { let id: String; let text: String; let done: Bool; let struck: Bool; let heading: String? }`
  - `struct DayPage: Codable, Equatable, Sendable { let day: String; let url: URL?; let items: [ToDoItem] }`
  - `enum DayRead: Equatable, Sendable { case page(DayPage), noEntry, failed(NotionResult) }`
  - `NotionClient.read(_ connection: NotionConnection, days: [String]) async -> [String: DayRead]`
  - `NotionClient.check(_:day:)` keeps its signature, built on `read`; a to-do struck and not ticked does not count as written.

**Rules:** items are to-do blocks with non-blank text, in page order. `struck` is true when every letter and digit is struck through (`annotations.strikethrough`, which may be absent); an unstruck leading P1, P2 or P3 tag is ignored. A `heading_1/2/3` names the blocks after it; a toggle or toggle heading names what is inside it; columns, callouts and sub-tasks keep the current name. Entries from every database dated that day are joined; `url` is the first entry with items, else the first entry. One lookup per month and one request per database across all the days asked.

- [ ] **Step 1: Write the failing tests**

```swift
struct NotionDayTests {
    private let day = "2026-12-07"
    private let entry = (200, #"{"results":[{"id":"page","url":"https://www.notion.so/page"}],"has_more":false,"next_cursor":null}"#)

    private func item(_ id: String, _ text: String, done: Bool = false) -> String {
        #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"\#(text)"}],"checked":\#(done)}}"#
    }
    private func titled(_ type: String, _ id: String, _ text: String, children: Bool = false) -> String {
        #"{"id":"\#(id)","type":"\#(type)","has_children":\#(children),"\#(type)":{"rich_text":[{"plain_text":"\#(text)"}]}}"#
    }

    @Test func readsToDosWithTheirHeadingsAndTicks() async {
        let fake = notion(blocks([item("a", "Call the bank"), titled("heading_2", "h", "Work"),
                                  item("b", "Send it", done: true), item("c", "   ")]), query: entry)
        let read = await fake.client.read(connection, days: [day])
        #expect(read[day] == .page(DayPage(day: day, url: URL(string: "https://www.notion.so/page"), items: [
            ToDoItem(id: "a", text: "Call the bank", done: false, struck: false, heading: nil),
            ToDoItem(id: "b", text: "Send it", done: true, struck: false, heading: "Work")])))
    }

    private func styled(_ id: String, _ parts: [(String, Bool)]) -> String {
        let text = parts.map { #"{"plain_text":"\#($0.0)","annotations":{"strikethrough":\#($0.1)}}"# }.joined(separator: ",")
        return #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[\#(text)],"checked":false}}"#
    }

    @Test func struckToDosAreReadAsStruck() async {
        let fake = notion(blocks([styled("a", [("Old idea", true)]), styled("b", [("P1 ", false), ("Send it", true)]),
                                  styled("c", [("Call ", false), ("Bob", true)])]), query: entry)
        guard case .page(let page) = await fake.client.read(connection, days: [day])[day] else { Issue.record("no page"); return }
        #expect(page.items.map(\.struck) == [true, true, false])
    }

    @Test func aDayOfOnlyStruckToDosIsNotWritten() async {
        let fake = notion(blocks([styled("a", [("Old idea", true)])]), query: entry)
        #expect(await fake.client.check(connection, day: day) == .noToDo)
    }

    @Test func aToggleNamesWhatIsInsideAndColumnsKeepTheName() async {
        let fake = notion(blocks([titled("toggle", "t", "Home", children: true),
                                  #"{"id":"cols","type":"column_list","has_children":true}"#], next: "more"), query: entry)
        fake.replies["GET /v1/blocks/t/children?page_size=100"] = blocks([item("a", "Water plants")])
        fake.replies["GET /v1/blocks/cols/children?page_size=100"] = blocks([item("b", "Read")])
        fake.replies["GET /v1/blocks/page/children?page_size=100&start_cursor=more"] = blocks([item("c", "Later")])
        guard case .page(let page) = await fake.client.read(connection, days: [day])[day] else { Issue.record("no page"); return }
        #expect(page.items.map(\.heading) == ["Home", nil, nil])
        #expect(page.items.map(\.id) == ["a", "b", "c"])
    }

    @Test func severalDaysShareTheLookup() async {
        let fake = notion(blocks([item("a", "x")]), query: entry)
        let read = await fake.client.read(connection, days: ["2026-12-07", "2026-12-08"])
        #expect(read.count == 2)
        let lookups = fake.requests.filter { $0.url?.path == "/v1/databases/\(database)" }
        #expect(lookups.count == 1)
    }

    @Test func aRejectedKeyFailsEveryDay() async {
        let fake = notion(blocks([]), query: (401, "{}"))
        let read = await fake.client.read(connection, days: ["2026-12-07", "2026-12-08"])
        #expect(read == ["2026-12-07": .failed(.badKey), "2026-12-08": .failed(.badKey)])
    }
}
```

- [ ] **Step 2:** `swift test` — expect a compile failure naming `read`.
- [ ] **Step 3:** Add the types and `read(_:days:)`; replace `hasToDo` with the item walk (same depth limit, never into `child_page` or `child_database`); make `check` map `.page` to `.ready` or `.noToDo`.
- [ ] **Step 4:** `swift test` — all pass, including the earlier Notion tests.
- [ ] **Step 5:** Commit `feat: read a day's to-dos from Notion`.

### Task 2: To-do rules

**Files:**
- Create: `FocusCore/Sources/FocusCore/ToDoList.swift`
- Test: `FocusCore/Tests/FocusCoreTests/ToDoListTests.swift`

**Interfaces:**
- Consumes: `ToDoItem` (Task 1).
- Produces:
  - `enum Priority: Int, Codable, Comparable, CaseIterable, Sendable { case p1 = 1, p2, p3 }` with `label` "P1"…
  - `struct ToDo: Equatable, Identifiable, Sendable { let id, title: String; let done, dropped, unclear: Bool; let priority: Priority?; let group: String }`, with `isOpen` (neither done nor dropped)
  - `struct PriorityMark: Codable, Equatable, Sendable { let level: Int; let typed: Int? }`: level 0 is "no priority"; `typed` is what the Notion text said when it was set
  - `enum ToDoFilter: String, CaseIterable, Sendable { case all, open, p1 }`
  - `ToDoList.typed(_ text: String) -> (priority: Priority?, title: String)`
  - `ToDoList.category(_ title: String) -> String` ("Work", "Calls and messages", "Money", "Health", "Learning", "Errands", "Other")
  - `ToDoList.build(_ items: [ToDoItem], marks: [String: PriorityMark]) -> [ToDo]` (a mark beats the typed priority until the typed one changes)
  - `ToDoList.queue(_:) -> [ToDo]` (open; clear before unclear; then priority, then page order)
  - `ToDoList.next(_ todos: [ToDo], chosen: String?) -> ToDo?` (`""` means no task)
  - `struct ToDoSection: Equatable, Identifiable, Sendable { let title: String; let todos: [ToDo] }`
  - `ToDoList.groups(_ todos: [ToDo], filter: ToDoFilter) -> [ToDoSection]` (open unclear ones under "Needs clarity", first; then groups in first-appearance order, each in queue order, then done, then dropped; `open` and `p1` leave done and dropped out)

**Rules:** `dropped` is a struck item that is not ticked; a ticked one is done whatever its style. `unclear` is an open one whose text ends in "?" or "？". The group is the item's heading, else its category. The first word decides before any other word (call, reply, email, message → calls; pay, transfer → money; buy, order, pick, clean, repair → errands; read, study, learn, practice → learning; run, walk, exercise, meditate → health); then nouns anywhere.

- [ ] **Step 1: Write the failing tests**

```swift
struct ToDoListTests {
    private func item(
        _ id: String, _ text: String, done: Bool = false, struck: Bool = false, heading: String? = nil
    ) -> ToDoItem {
        ToDoItem(id: id, text: text, done: done, struck: struck, heading: heading)
    }

    @Test(arguments: [("P1 Send it", 1, "Send it"), ("p2: Call", 2, "Call"), ("[P3] Read", 3, "Read")])
    func readsAPriorityTypedInNotion(text: String, level: Int, title: String) {
        #expect(ToDoList.typed(text).priority == Priority(rawValue: level))
        #expect(ToDoList.typed(text).title == title)
    }

    @Test(arguments: ["Pay the bill", "P1000 words", "P4 later", "P1"])
    func leavesOtherTextAlone(text: String) {
        #expect(ToDoList.typed(text).priority == nil && ToDoList.typed(text).title == text)
    }

    @Test(arguments: [
        ("Call the bank", "Calls and messages"), ("Buy a phone charger", "Errands"),
        ("Send the project proposal", "Work"), ("Pay the electricity bill", "Money"),
        ("Gym at 7", "Health"), ("Read chapter 4", "Learning"),
        ("Book train tickets", "Errands"), ("Water plants", "Other"),
    ])
    func sortsIntoGroups(title: String, group: String) {
        #expect(ToDoList.category(title) == group)
    }

    @Test func queueIsByPriorityThenPageAndAMarkWins() {
        let todos = ToDoList.build(
            [item("a", "One"), item("b", "P1 Two"), item("c", "Three"), item("d", "P2 Four", done: true), item("e", "P1 Five")],
            marks: ["c": PriorityMark(level: 2, typed: nil), "e": PriorityMark(level: 0, typed: 1)])
        #expect(ToDoList.queue(todos).map(\.id) == ["b", "c", "a", "e"])
        #expect(ToDoList.next(todos, chosen: nil)?.id == "b")
        #expect(ToDoList.next(todos, chosen: "a")?.id == "a")
        #expect(ToDoList.next(todos, chosen: "d")?.id == "b")
        #expect(ToDoList.next(todos, chosen: "") == nil)
    }

    @Test func groupsKeepPageOrderAndFilter() {
        let todos = ToDoList.build(
            [item("a", "Call mum"), item("b", "Ship", heading: "Launch"), item("c", "P1 Test", heading: "Launch"),
             item("d", "Reply to Sam", done: true)], marks: [:])
        let all = ToDoList.groups(todos, filter: .all)
        #expect(all.map(\.title) == ["Calls and messages", "Launch"])
        #expect(all.map { $0.todos.map(\.id) } == [["a", "d"], ["c", "b"]])
        #expect(ToDoList.groups(todos, filter: .p1).map(\.title) == ["Launch"])
    }

    @Test func struckToDosAreOutOfTheWay() {
        let todos = ToDoList.build([item("a", "P1 Old idea", struck: true), item("b", "Call mum")], marks: [:])
        #expect(todos[0].dropped && !todos[0].isOpen)
        #expect(ToDoList.queue(todos).map(\.id) == ["b"])
        #expect(ToDoList.next(todos, chosen: "a")?.id == "b")
        #expect(ToDoList.groups(todos, filter: .open).flatMap(\.todos).map(\.id) == ["b"])
        let ticked = ToDoList.build([item("c", "Shipped", done: true, struck: true)], marks: [:])[0]
        #expect(ticked.done && !ticked.dropped)
    }

    @Test func questionsNeedClarityAndWaitTheirTurn() {
        let todos = ToDoList.build(
            [item("a", "P1 Which venue?"), item("b", "Call mum"), item("c", "Old plan?", done: true)], marks: [:])
        #expect(todos.map(\.unclear) == [true, false, false])
        #expect(ToDoList.queue(todos).map(\.id) == ["b", "a"])
        #expect(ToDoList.groups(todos, filter: .all).map(\.title) == ["Needs clarity", "Calls and messages", "Other"])
    }

    @Test func aPriorityChangedInNotionBeatsAnOlderOne() {
        let marks = ["a": PriorityMark(level: 3, typed: 2)]
        #expect(ToDoList.build([item("a", "P2 Ship")], marks: marks)[0].priority == .p3)
        #expect(ToDoList.build([item("a", "P1 Ship")], marks: marks)[0].priority == .p1)
    }
}
```

- [ ] **Step 2:** `swift test` — compile failure naming `ToDoList`.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `swift test` — pass.
- [ ] **Step 5:** Commit `feat: rules for priorities, groups and next up`.

### Task 3: Planned days as a list

**Files:**
- Modify: `FocusCore/Sources/FocusCore/TodoGate.swift`
- Test: `FocusCore/Tests/FocusCoreTests/TodoGateTests.swift` (update the uses of `confirmedDay`)

**Interfaces:**
- Produces:
  - `TodoState(enabled: Bool = true, confirmedDays: [String] = [], plannedDays: [String] = [])`; decodes an old `confirmedDay` into both lists; each list keeps its newest 400.
  - `TodoGate.confirm(day: String? = nil, planned: Bool = true)`, `unconfirm(_ day: String)`, `forget(from day: String)` (drops that day and later), `plannedDays: [String]` (observable)
  - `TodoRules.day(_:calendar:)` always counts in the Gregorian calendar, using the given time zone.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func anOlderFileKeepsItsConfirmedDay() throws {
    let store = temporaryStore()
    try store.save(TodoState())
    try Data(#"{"enabled":true,"confirmedDay":"2026-12-07"}"#.utf8).write(to: store.url)
    #expect(try store.read() == TodoState(confirmedDays: ["2026-12-07"], plannedDays: ["2026-12-07"]))
}

@Test func daysAreOrdinaryOnesWhateverThePhoneUses() {
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = calendar.timeZone
    #expect(TodoRules.day(at(10), calendar: buddhist) == "2026-12-07")
}
```

and in `TodoGateTests`:

```swift
@Test func confirmingTomorrowLeavesTodayOpen() {
    let gate = gate(); gate.refresh()
    gate.confirm(day: "2026-12-08")
    #expect(gate.isPending)
    clock.now = at(10, day: 8); gate.refresh()
    #expect(!gate.isPending)
    gate.unconfirm("2026-12-08")
    #expect(gate.isPending)
}

@Test func thePINUnblocksWithoutCountingAsAPlan() {
    let gate = gate(); gate.refresh()
    gate.confirm(planned: false)
    #expect(!gate.isPending && gate.plannedDays.isEmpty)
}

@Test func forgettingReopensTodayAndKeepsEarlierDays() throws {
    try store.save(TodoState(confirmedDays: ["2026-12-06", "2026-12-07"], plannedDays: ["2026-12-06", "2026-12-07"]))
    let gate = gate(); gate.refresh()
    gate.forget(from: "2026-12-07")
    #expect(gate.isPending && gate.plannedDays == ["2026-12-06"])
}
```

- [ ] **Step 2:** `swift test` — compile failure.
- [ ] **Step 3:** Implement. Confirming a day twice adds it once.
- [ ] **Step 4:** `swift test` — pass; `scripts/test.sh` — builds (the monitor and shield read the same state).
- [ ] **Step 5:** Commit `feat: keep planned days as a list`.

### Task 4: The to-do board

**Files:**
- Create: `FocusCore/Sources/FocusCore/ToDoBoard.swift`, `ToDoStore.swift`
- Modify: `FocusCore/Sources/FocusCore/NotionGate.swift`
- Test: `FocusCore/Tests/FocusCoreTests/ToDoBoardTests.swift`, `NotionFakes.swift` (answers per day)

**Interfaces:**
- Consumes: Tasks 1–3.
- Produces:
  - `NotionGate.read(days: [String]) async -> [String: DayRead]?` (nil when not connected), `day(_ offset: Int) -> String`, `rootURL: URL?` (`https://www.notion.so/<id>`)
  - `struct DayCount: Codable, Equatable, Sendable { let done, total: Int }` (dropped to-dos left out)
  - `struct ToDoData: Codable, Equatable, Sendable { page: DayPage?; readAt, plannedAt: Date?; marks: [String: PriorityMark]; estimates: [String: Int]; chosen: String?; counts: [String: DayCount] }`, every field optional in the file
  - `ToDoStore(url:)` with `read() throws` and `save(_:)`, behaving like `TodoStateStore`
  - `@MainActor @Observable final class ToDoBoard`, `init(store:notion:check:calendar:clock:)`:
    `todos: [ToDo]` (today's only), `next: ToDo?`, `readAt`, `plannedAt: Date?`, `problem: NotionResult?`, `isReading`, `tomorrowPlanned: Bool`, `todayURL`, `tomorrowURL: URL?`,
    `refresh(force: Bool = false) async`, `setPriority(_ priority: Priority?, for id: String)`, `setEstimate(_ minutes: Int, for id: String)`, `estimate(for id: String) -> Int?`, `choose(_ id: String?)`, `count(for day: String) -> DayCount?`, `clear()`

**Rules:**
- `refresh` asks for today and tomorrow, and yesterday too on the first read of a new day. Without `force` it does nothing within 30 seconds of the last read, or while one is running.
- Today with a to-do that is not dropped: `check.confirm(day:)`, and `plannedAt` set once. A confirmed today is never taken back.
- `setPriority` saves a `PriorityMark` with what the item's text says now.
- Tomorrow with a to-do: confirm it. Read successfully with none: `check.unconfirm`.
- A failed read keeps the last list and changes no day.
- After a successful non-empty read, drop marks, estimates and `chosen` for IDs no longer there (`""` stays).
- The yearly trim: `counts` keeps 400 days.

- [ ] **Step 1: Write the failing tests.** `FakeNotion` gains `byDay: [String: (Int, String)]`, used when a query's body contains that day. Each test builds a board on temporary stores, a fixed 10:00 clock on 2026-12-07 (`Asia/Kolkata`) and a connected vault.

```swift
@Test func aWrittenDayUnblocksTodayAndTomorrow() async throws
// entries both days, page has items "a" (done), "b", "c"
// expect: !check.isPending; try checkStore.read().confirmedDays == ["2026-12-07", "2026-12-08"]
// board.todos.map(\.id) == ["a","b","c"]; board.tomorrowPlanned; board.count(for: "2026-12-07") == DayCount(done: 1, total: 3)

@Test func anUnwrittenTomorrowIsNotUnblocked() async
// first refresh: tomorrow written; second (force): byDay["2026-12-08"] = noPage
// expect: !board.tomorrowPlanned; confirmedDays == ["2026-12-07"]

@Test func offlineKeepsTheListAndChangesNoDay() async
// refresh, then fake.replies = [:], fake.byDay = [:]; refresh(force: true)
// expect: board.todos unchanged; board.problem == .unreachable; board.readAt unchanged; confirmedDays unchanged

@Test func yesterdaysListIsNeverTodays() async
// refresh at 10:00, move clock to 2026-12-08 00:01, new board on the same store, no refresh
// expect: board.todos.isEmpty; board.next == nil

@Test func marksFollowTheCurrentPage() async
// setPriority(.p1, for: "b"); choose("b"); refresh(force:) with "b" gone
// expect: board.next?.id == "c"; stored marks["b"] == nil; stored chosen == nil

@Test func readsAreNotRepeatedWithinHalfAMinute() async
// refresh(); refresh() → request count unchanged; refresh(force: true) → grows

@Test func aDamagedFileIsLeftAlone() async
// write "nonsense" to the store; refresh → file bytes unchanged

@Test func toDosAddedAndStruckDuringTheDayShowAtTheNextRead() async
// read "b", "c"; then "b" struck and "d" added; refresh(force: true)
// expect: board.todos.map(\.id) == ["b","c","d"]; todos[0].dropped; count == DayCount(done: 0, total: 2); next?.id == "c"
```

- [ ] **Step 2:** `swift test` — compile failure naming `ToDoBoard`.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `swift test` — pass.
- [ ] **Step 5:** Commit `feat: to-do board with cache and planned days`.

### Task 5: Sessions carry a to-do

**Files:**
- Modify: `FocusCore/Sources/FocusCore/Session.swift`, `SessionEngine.swift`, `Services.swift`, `FocusModel.swift`, `BlockStateStore.swift`, `FocusActivityAttributes.swift`
- Modify: `Focus/Platform/ScreenTimeBlocker.swift`, `LiveActivityController.swift`, `SilentPlatform.swift`, `Focus/Views/CountdownView.swift`, `DoneView.swift`, `FocusShared/SharedBlock.swift`, `FocusShield/ShieldDataSource.swift`, `FocusWidgets/FocusWidgetBundle.swift`
- Test: `FocusModelTests.swift`, `BlockLiftTests.swift`

**Interfaces:**
- Produces:
  - `ActiveSession.task: String?`, `SessionRecord.task: String?`
  - `FocusData.start(minutes: Int, task: String? = nil, now: Date, secondsPerMinute: TimeInterval = 60)`, `FocusModel.start(minutes: Int, task: String? = nil) throws`
  - `Blocking.block(now: Date, until end: Date, task: String?) -> Bool`
  - `BlockStateStore.save(sessionEnd: Date?, task: String? = nil)`, `task() -> String?`
  - `FocusActivityAttributes(startedAt: Date, task: String?)`

- [ ] **Step 1: Write the failing tests** (`FakeBlocker` records `task`)

```swift
@Test func aSessionCarriesItsToDoToTheBlockAndTheRecord() throws {
    blocker.works = true
    let model = makeModel()
    try model.start(minutes: 20, task: "Send the proposal")
    #expect(blocker.task == "Send the proposal")
    clock.advance(1200)
    model.tick()
    #expect(model.completedSession?.task == "Send the proposal")
}

@Test func theBlockedScreenCanReadTheToDo() throws {
    let store = BlockStateStore(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/block.json"))
    try store.save(sessionEnd: Date(timeIntervalSinceReferenceDate: 1), task: "Send it")
    #expect(store.task() == "Send it")
    try store.save(sessionEnd: nil)
    #expect(store.task() == nil)
}
```

- [ ] **Step 2:** `swift test` — compile failure.
- [ ] **Step 3:** Implement. Copy: countdown shows "Focusing on" and the name (identifier `countdown-task`) instead of "Stay focused"; Done reads "Done. 20 minutes on <task>."; the shield subtitle is the name, a new line, then the end time; the Lock Screen shows the name in place of "Stay focused". Without a to-do all four stay as now.
- [ ] **Step 4:** `swift test` and `scripts/test.sh` — pass.
- [ ] **Step 5:** Commit `feat: sessions can be for a to-do`.

### Task 6: Today, To-dos, Progress

**Files:**
- Rename: `Focus/Views/HomeView.swift` → `TodayView.swift`
- Create: `Focus/Views/ToDosView.swift` (for now: title and "Connect Notion in Settings to see your to-dos.")
- Modify: `MainTabView.swift`, `AppEnvironment.swift` (`AppTab { today, todos, progress }`; `FOCUS_UITEST_SCREEN=settings` still opens Settings), `SettingsView.swift` (Done button, `settings-done`), `StatsView.swift` (title "Progress")
- Test: `FocusUITests/FlowUITests.swift`

**Interfaces:**
- Produces: Settings is a sheet opened by Today's toolbar button `settings`.

- [ ] **Step 1:** Update the screen tests: tab names "Today", "To-dos", "Progress"; every visit to Settings is `app.buttons["settings"].tap()`, leaving with `app.buttons["settings-done"].tap()`.
- [ ] **Step 2:** `scripts/ui_test.sh` — the Settings tests fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `scripts/ui_test.sh` — pass.
- [ ] **Step 5:** Commit `feat: Today, To-dos and Progress tabs`.

### Task 7: To-dos tab

**Files:**
- Create: `Focus/Views/PriorityChip.swift`
- Modify: `ToDosView.swift`, `AppEnvironment.swift` (`static let board`, file `todos.json` in Application Support, temporary in tests), `FocusApp.swift` (`refresh(force: true)` every time the app comes back), `RootView.swift` (`refresh()` when it first shows), `NotionSetupView.swift` (after connecting: `todo.forget(from: today)`, `board.refresh(force: true)`), `SettingsView.swift` (after disconnecting: `board.clear()`), `Platform/NotionTransport.swift`
- Test: `FlowUITests.swift`

**Interfaces:**
- Consumes: `ToDoBoard`, `ToDoList.groups`.
- Produces: stand-in mode `list`: "Call the bank", "Which venue?"; heading "Work"; "P1 Send the proposal", "Review the draft", "File notes" (done), "Old idea" (struck). Every day answers with this page.

- [ ] **Step 1: Write the failing test**

```swift
func testToDosAreListedByGroupAndTakeAPriority() {
    let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
    app.tabBars.buttons["To-dos"].tap()
    XCTAssertTrue(app.staticTexts["Send the proposal"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["WORK"].exists)
    XCTAssertTrue(app.staticTexts["NEEDS CLARITY"].exists)
    XCTAssertTrue(app.staticTexts["Not needed"].exists)
    XCTAssertTrue(app.staticTexts["1 of 5 done"].exists)
    let chip = app.buttons["priority-Review the draft"]
    XCTAssertEqual(chip.label, "Set priority")
    chip.tap()
    app.buttons["P2 · Should do"].tap()
    XCTAssertEqual(chip.label, "P2")
    chip.tap()
    app.buttons["P1 · Must do today"].tap()
    XCTAssertEqual(chip.label, "P1")
    app.buttons["filter-p1"].tap()
    XCTAssertFalse(app.staticTexts["Call the bank"].exists)
    snapshot("todos")
}
```

- [ ] **Step 2:** `scripts/ui_test.sh testToDosAreListedByGroupAndTakeAPriority` — fails.
- [ ] **Step 3:** Implement as on the design canvas: progress line and bar, "Read at h:mm", filters, groups headed by the title in capitals (the text itself uppercased) with "Focus on these" (starts `lastMinutes` with the group's name), pull to refresh, refresh and open-today buttons. `PriorityChip` is a menu: "P1 · Must do today", "P2 · Should do", "P3 · If there's time", "No priority". "Needs clarity" has "Add detail in Notion" in place of focus. Dropped rows are struck, dimmed and marked "Not needed", with no chip. Rows keep their places while priorities change and re-order when the tab is next opened. States: not connected, reading, no to-do today, offline (list plus the message).
- [ ] **Step 4:** `scripts/ui_test.sh` — pass.
- [ ] **Step 5:** Commit `feat: To-dos tab`.

### Task 8: Today follows the day

**Files:**
- Create: `FocusCore/Sources/FocusCore/TodayRules.swift`
- Modify: `TodayView.swift`, `TodoCard.swift`, `FocusModel.swift` (`openNotion(_ page: URL?)`: tries `notion://` for the page, then the link, then the app)
- Test: `TodayRulesTests.swift`, `FocusModelTests.swift`, `FlowUITests.swift`

**Interfaces:**
- Produces: `enum TodayPhase: Equatable, Sendable { case plan, work, wrapUp }`, `TodayRules.phase(planNeeded: Bool, hour: Int, done: Int, total: Int) -> TodayPhase`

- [ ] **Step 1: Write the failing tests**

```swift
@Test(arguments: [
    (true, 22, 0, 0, TodayPhase.plan), (false, 10, 3, 7, .work), (false, 20, 3, 7, .wrapUp),
    (false, 11, 7, 7, .wrapUp), (false, 11, 0, 0, .work),
])
func theDayDecidesTheScreen(planNeeded: Bool, hour: Int, done: Int, total: Int, phase: TodayPhase) {
    #expect(TodayRules.phase(planNeeded: planNeeded, hour: hour, done: done, total: total) == phase)
}

@Test func aNotionPageOpensInTheAppFirst() async {
    opener.openable = ["notion://www.notion.so/page"]
    let model = makeModel()
    await model.openNotion(URL(string: "https://www.notion.so/page"))
    #expect(opener.attempts == ["notion://www.notion.so/page"] && model.openFailureMessage == nil)
}
```

Screen tests: change the three Notion card tests so nothing is tapped to check (`ready`: card goes by itself; `noToDo`: card stays and `todo-check` exists; `unreachable`: `todo-pin` appears and works), and add:

```swift
func testNextUpStartsASessionForThatToDo() {
    let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list", "FOCUS_SECONDS_PER_MINUTE": "3"])
    XCTAssertTrue(app.staticTexts["next-title"].waitForExistence(timeout: 5))
    XCTAssertEqual(app.staticTexts["next-title"].label, "Send the proposal")
    app.buttons["preset-1"].tap()
    app.buttons["start"].tap()
    XCTAssertEqual(app.staticTexts["countdown-task"].label, "Send the proposal")
    XCTAssertTrue(app.staticTexts["Done. 1 minute on Send the proposal."].waitForExistence(timeout: 20))
}
```

- [ ] **Step 2:** Run both — fail.
- [ ] **Step 3:** Implement. `planNeeded` is blocking ready and `todo.isPending`. With Notion the card has "Open today in Notion" (filled), "Check again" (`todo-check`), status "Checked h:mm. No to-do yet." and, on a fault, the message and `todo-pin` (`confirm(planned: false)`); Start below is pale. Without Notion the card is as now. In `work`: three tiles, Next up with its `PriorityChip` and Change (menu of open to-dos and "No task"), lengths preselected from the estimate until the user taps one, Start, "Then: …". Without Notion: no tiles or Next up; today's line stays. `wrapUp` shows the `work` screen until Task 12.
- [ ] **Step 4:** `swift test`, `scripts/ui_test.sh` — pass.
- [ ] **Step 5:** Commit `feat: Today shows what to do next`.

## Stage 2

### Task 9: Sort priorities

**Files:**
- Create: `Focus/Views/SortView.swift`
- Modify: `ToDosView.swift`, `TodayView.swift`
- Test: `FlowUITests.swift`

**Interfaces:**
- Consumes: `board.setPriority`, `board.setEstimate`.

- [ ] **Step 1: Write the failing test**

```swift
func testSortingGivesEachToDoAPriority() {
    let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
    app.tabBars.buttons["To-dos"].tap()
    app.buttons["sort"].tap()
    XCTAssertTrue(app.staticTexts["1 of 3"].waitForExistence(timeout: 5))
    app.buttons["time-20"].tap()
    app.buttons["sort-p2"].tap()
    XCTAssertTrue(app.staticTexts["2 of 3"].waitForExistence(timeout: 5))
    app.buttons["sort-p1"].tap()
    XCTAssertTrue(app.staticTexts["3 of 3"].waitForExistence(timeout: 5))
    app.buttons["sort-skip"].tap()
    XCTAssertTrue(app.staticTexts["All sorted"].waitForExistence(timeout: 5))
}
```

- [ ] **Step 2:** Run it — fails.
- [ ] **Step 3:** Implement: the open to-dos with no priority when the sheet opens (all open ones when none is unsorted), one at a time in queue order; estimates 10, 20, 30, 60; Skip leaves it unsorted. Footer "Up to three P1s keeps a day doable.", or "That's N P1s. Three is plenty for one day." past three. Entry points: the button on To-dos, and a row on Today while anything is unsorted.
- [ ] **Step 4:** `scripts/ui_test.sh` — pass.
- [ ] **Step 5:** Commit `feat: sort priorities one at a time`.

### Task 10: Daily reminders

**Files:**
- Create: `FocusCore/Sources/FocusCore/DayReminders.swift`
- Modify: `ReminderPlan.swift` (`Reminder.action`), `ToDoStore.swift` (`ReminderSettings(on: true, times: [660, 960, 1260])`, minutes after midnight), `ToDoBoard.swift` (settings), `Platform/UserNotifier.swift`, `AppDelegate.swift`, `SettingsView.swift`, `FocusApp.swift`
- Test: `DayRemindersTests.swift`, `FlowUITests.swift`

**Interfaces:**
- Produces:
  - `struct ReminderAction: Equatable, Sendable { let minutes: Int; let task: String }`
  - `struct DayReminderInput: Equatable, Sendable { now: Date; times: [Int]; checkOn, todayPending, connected, anyDone, sessionToday, tomorrowPlanned: Bool; open, important: [String]; topMinutes: Int; sessionEnd: Date? }`
  - `DayReminders.ids = ["focus.day.plan", "focus.day.start", "focus.day.check", "focus.day.tomorrow"]`
  - `DayReminders.plan(_ input: DayReminderInput, calendar: Calendar) -> [Reminder]`
  - `@MainActor final class DayPlanner` with `init(model: FocusModel, board: ToDoBoard, check: TodoGate, notifier: any Notifying, calendar:clock:)`, `reschedule()` (builds the input, cancels `ids`, schedules) and `sync() async` (`check.refresh()`, a forced read, then `reschedule()`)

**Rules and copy:** each at its time today, only if still ahead and after `sessionEnd`.

| ID | Condition | Title | Body |
|---|---|---|---|
| plan (9:00 today, else tomorrow) | `checkOn` and that day unplanned | Plan your day | Connected: "Only essentials work until today has a to-do." Else "Only essentials work until you confirm your to-dos." |
| start | connected, not `anyDone`, not `sessionToday`, `open` not empty | Start with your top to-do | "<first>, about N minutes." with action |
| check | connected, `important` not empty | "1 important to-do still open" / "N important to-dos still open" | names joined by ", " and "." |
| tomorrow | connected, not `tomorrowPlanned` | Plan tomorrow | `checkOn`: "Write tomorrow's to-dos and 9am passes without a block." Else "Write tomorrow's to-dos tonight." |

- [ ] **Step 1: Write the failing tests** — one fixed input at 08:00, then one change per test:

```swift
@Test func aFreshMorningPlansAllFour()          // ids == DayReminders.ids; delays == [3600, 10800, 28800, 46800]
@Test func nothingPastIsScheduled()             // now 17:00 → ids == ["focus.day.plan" (tomorrow 9:00), "focus.day.tomorrow"]
@Test func doneWorkAndPlansSilenceTheirReminders()  // anyDone, important [], tomorrowPlanned → ids == ["focus.day.plan"]
@Test func aRunningSessionIsNotInterrupted()    // sessionEnd 11:30 → no "focus.day.plan" today, no "focus.day.start"
@Test func namesTheImportantOnes()              // title == "2 important to-dos still open", body == "Call the bank, Review the draft."

@Test func aReminderFromAnotherDayStartsNothing() {
    #expect(!DayReminders.mayStart(deliveredAt: at(11, day: 6), now: at(9), calendar: calendar))
    #expect(DayReminders.mayStart(deliveredAt: at(11), now: at(12), calendar: calendar))
}
```

`DayPlanner` gets one test, on a connected board at 08:00:

```swift
@Test func syncingReadsAndReschedules() async
// an open "P1 Call the bank" → pending ids contain "focus.day.check"; tick it, sync() → they do not
```

`DayReminders.mayStart(deliveredAt: Date, now: Date, calendar: Calendar) -> Bool` is true on the same day. Starting twice is already refused by the model (`startingTwiceKeepsOneSession`).

- [ ] **Step 2:** `swift test` — compile failure.
- [ ] **Step 3:** Implement the planner; reschedule (cancel `ids`, add) after every board refresh, session start and end, and settings change. The action registers one category whose button reads "Focus N min"; `didReceive` starts only when no session runs. Settings: "Daily reminders" switch (`reminders-toggle`) and three times.
- [ ] **Step 4:** `swift test`, `scripts/ui_test.sh` — pass.
- [ ] **Step 5:** Commit `feat: daily reminders`.

### Task 10b: Read in the background

**Files:** Modify `project.yml` (`UIBackgroundModes: [fetch]`, `BGTaskSchedulerPermittedIdentifiers: [io.github.krsubham48.focus.refresh]`), `Focus/FocusApp.swift`, `Focus/AppEnvironment.swift`, `Focus/Platform/KeychainStore.swift`, `docs/device-checks.md`, `README.md`.

**Interfaces:** Consumes `DayPlanner.sync()`.

**Rules:** ask for a refresh (earliest in 30 minutes) each time the app leaves the screen and at the start of each background run, only while Notion is connected. The Notion key uses `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, applied to a saved key at the next launch with `SecItemUpdate`; the PIN item is unchanged. System glue, so no unit test; `DayPlanner` is already tested.

- [ ] **Step 1:** Implement.
- [ ] **Step 2:** `scripts/test.sh` — builds; the built `Info.plist` has both keys.
- [ ] **Step 3:** Device check row: with Focus closed for some hours, a to-do written for tomorrow means no 9am block. README: Focus also reads Notion in the background. Commit `feat: read Notion in the background`.

## Stage 3

### Task 11: Progress

**Files:** Modify `Stats.swift`, `StatsView.swift`. Test: `StatsTests.swift`, `FlowUITests.swift`.

**Interfaces:** Produces `Stats.streak(planned: [String], today: String) -> Int`: days in a row ending today, or yesterday while today is not yet planned.

- [ ] **Step 1: Write the failing test**

```swift
@Test(arguments: [
    (["2026-12-04", "2026-12-05", "2026-12-06", "2026-12-07"], 4),
    (["2026-12-05", "2026-12-06"], 2), (["2026-12-04"], 0), (["2026-12-07", "2026-12-08"], 1),
])
func countsPlannedDaysInARow(planned: [String], expected: Int) {
    #expect(Stats.streak(planned: planned, today: "2026-12-07") == expected)
}

@Test func theStreakCrossesAMonth() {
    #expect(Stats.streak(planned: ["2026-11-30", "2026-12-01"], today: "2026-12-01") == 2)
}
```

- [ ] **Step 2:** `swift test` — fails.
- [ ] **Step 3:** Implement; add the streak card (`streak`), the week's "To-dos done" bar and the to-do count on each day line. Hide the to-do parts when there are no counts.
- [ ] **Step 4:** `swift test`, `scripts/ui_test.sh` — pass.
- [ ] **Step 5:** Commit `feat: streak and to-dos on Progress`.

### Task 12: Evening, readability, documents

**Files:** Modify `TodayView.swift`, `AppEnvironment.swift` (`FOCUS_UITEST_HOUR`, 10 unless a test says otherwise), `Theme.swift`, new colour `Muted` (light `4D3B6B`, dark `B9A9D6`), the views using `.secondary`, `FocusShield/ShieldDataSource.swift`, `QuickAppGrid.swift` (four columns, two at accessibility sizes), `README.md`, `docs/device-checks.md`. Test: `FlowUITests.swift`.

- [ ] **Step 1: Write the failing test**

```swift
func testTheEveningWrapsUpAndStillStarts() {
    let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list", "FOCUS_UITEST_HOUR": "21"])
    XCTAssertTrue(app.buttons["open-tomorrow"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["1 of 5 done"].exists)
    XCTAssertTrue(app.buttons["start"].exists)
    snapshot("wrapup")
}
```

- [ ] **Step 2:** Run it — fails.
- [ ] **Step 3:** Implement the wrap-up (totals, still open with their `PriorityChip`s, "Open tomorrow in Notion" filled, whether tomorrow is planned; lengths and a pale Start below). Replace `.secondary` with `Color.muted`.
- [ ] **Step 4:** `scripts/test.sh`, `scripts/ui_test.sh` in light and dark; look at the screenshots.
- [ ] **Step 5:** In the store-readiness task of `2026-12-01-focus-1.0.md`, add that the privacy page covers the to-dos, priorities and counts kept on the phone. README: the new tabs, what is kept on the phone. Device checks: to-dos match the real page; adding and striking one in Notion shows on coming back; one ending in "?" sits under Needs clarity; a to-do written the night before means no 9am block; each reminder arrives and "Focus 30 min" starts; the shield and Lock Screen show the to-do. Commit `feat: evening wrap-up and readable text`, install on the iPhone.
