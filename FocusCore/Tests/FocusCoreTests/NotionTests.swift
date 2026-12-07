import Foundation
import Testing

@testable import FocusCore

struct NotionLinkTests {
    @Test(arguments: [
        "https://www.notion.so/me/0123456789abcdef0123456789abcdef?v=ffffffffffffffffffffffffffffffff",
        "https://app.notion.com/p/Daily-0123456789abcdef0123456789abcdef",
        "  0123456789ABCDEF0123456789ABCDEF\n",
        "01234567-89ab-cdef-0123-456789abcdef",
    ])
    func findsTheDatabaseInALink(link: String) {
        #expect(NotionLink.databaseID(from: link) == database)
    }

    @Test(arguments: ["", "https://www.notion.so/", "not a link", "https://example.com/abc123"])
    func rejectsOtherText(link: String) {
        #expect(NotionLink.databaseID(from: link) == nil)
    }
}

struct NotionClientTests {
    private let day = "2026-12-07"

    @Test func aToDoInTodaysEntryIsEnough() async {
        let fake = notion(blocks([#"{"id":"p","type":"paragraph","has_children":false}"#, todo("Call the bank")]))
        #expect(await fake.client.check(connection, day: day) == .ready)
    }

    @Test func asksForTodaysDateWithTheUsersKey() async throws {
        let fake = notion(blocks([todo("x")]))
        _ = await fake.client.check(connection, day: day)
        let query = try #require(fake.requests.first { $0.httpMethod == "POST" })
        #expect(query.url?.host == "api.notion.com")
        #expect(query.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(query.value(forHTTPHeaderField: "Notion-Version") == "2026-03-11")
        let data = try #require(query.httpBody)
        let json = try JSONSerialization.jsonObject(with: data)
        let body = try #require(json as? [String: Any])
        let filter = try #require(body["filter"] as? [String: Any])
        #expect(filter["property"] as? String == "Date")
        #expect((filter["date"] as? [String: String]) == ["equals": day])
    }

    @Test func noEntryForTodayIsSaid() async {
        #expect(await notion(blocks([]), query: noPage).client.check(connection, day: day) == .noEntry)
    }

    @Test(arguments: [
        [String](),
        [#"{"id":"p","type":"paragraph","has_children":false}"#],
        [todo("   ")],
        [todo("")],
    ])
    func aBodyWithoutAWrittenToDoIsNotEnough(items: [String]) async {
        #expect(await notion(blocks(items)).client.check(connection, day: day) == .noToDo)
    }

    @Test func looksInsideTogglesAndAtLaterPages() async {
        let fake = notion(blocks([#"{"id":"toggle","type":"toggle","has_children":true}"#], next: "more"))
        fake.replies["GET /v1/blocks/toggle/children?page_size=100"] = blocks([])
        fake.replies["GET /v1/blocks/page/children?page_size=100&start_cursor=more"] = blocks([todo("Later")])
        #expect(await fake.client.check(connection, day: day) == .ready)
    }

    @Test func doesNotReadOtherPagesLinkedInTheBody() async {
        let fake = notion(blocks([#"{"id":"sub","type":"child_page","has_children":true}"#]))
        #expect(await fake.client.check(connection, day: day) == .noToDo)
        let paths = fake.requests.compactMap { $0.url?.path }
        #expect(!paths.contains("/v1/blocks/sub/children"))
    }

    @Test(arguments: [
        (401, NotionResult.badKey), (403, .noAccess), (404, .noAccess), (400, .noDateField),
        (429, .unreachable), (503, .unreachable),
    ])
    func failuresAreToldApart(status: Int, expected: NotionResult) async {
        let fake = notion(blocks([]), query: (status, "{}"))
        #expect(await fake.client.check(connection, day: day) == expected)
    }

    @Test func noInternetOrNonsenseIsUnreachable() async {
        #expect(await FakeNotion([:]).client.check(connection, day: day) == .unreachable)
        #expect(await notion((200, "nonsense")).client.check(connection, day: day) == .unreachable)
    }

    @Test func onlyAFaultTheUserCannotFixTodayAllowsThePIN() {
        let allowed: [NotionResult] = [.badKey, .noAccess, .noDatabase, .noDateField, .unreachable]
        let refused: [NotionResult] = [.ready, .noEntry, .noToDo]
        let all = allowed.filter { $0.allowsPIN }
        let none = refused.filter { $0.allowsPIN }
        #expect(all == allowed)
        #expect(none.isEmpty)
    }
}

struct NotionVaultTests {
    @Test func keepsAndForgetsTheConnection() throws {
        let vault = NotionVault(store: MemorySecretStore())
        #expect(vault.connection == nil)
        try vault.save(connection)
        #expect(vault.connection == connection)
        vault.clear()
        #expect(vault.connection == nil)
    }
}

@MainActor struct NotionGateTests {
    private let vault = NotionVault(store: MemorySecretStore())

    private func gate(_ fake: FakeNotion, now: Date = Date(timeIntervalSince1970: 1_796_587_200)) -> NotionGate {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        let calendar = buddhist
        return NotionGate(vault: vault, client: fake.client, calendar: calendar, clock: { now })
    }

    @Test func connectsEvenBeforeTodaysEntryExists() async {
        let gate = gate(notion(blocks([]), query: noPage))
        #expect(await gate.connect(key: " test-key \n", link: database) == nil)
        #expect(gate.isConnected)
        #expect(vault.connection == connection)
    }

    @Test func doesNotConnectWithAKeyNotionRejects() async {
        let gate = gate(notion(blocks([]), query: (401, "{}")))
        #expect(await gate.connect(key: "test-key", link: database) == NotionResult.badKey.message)
        #expect(!gate.isConnected && vault.connection == nil)
    }

    @Test func saysWhatIsMissingBeforeAsking() async {
        let fake = FakeNotion([:])
        let gate = gate(fake)
        #expect(await gate.connect(key: "  ", link: database) == "Paste the access key.")
        #expect(await gate.connect(key: "k", link: "hello") == "That doesn't look like a Notion link.")
        #expect(fake.requests.isEmpty)
    }

    /// Notion wants the ordinary calendar, whatever the phone is set to.
    @Test func asksForTheGregorianDateWhereTheUserIs() async throws {
        try vault.save(connection)
        let fake = notion(blocks([todo("x")]))
        // 2026-12-07 01:30 in India, still 6 December in UTC.
        #expect(await gate(fake).verify() == .ready)
        let sent = try #require(fake.requests.first { $0.httpMethod == "POST" }?.httpBody)
        #expect(String(decoding: sent, as: UTF8.self).contains("2026-12-07"))
    }

    @Test func disconnectingForgetsTheKey() throws {
        try vault.save(connection)
        let gate = gate(FakeNotion([:]))
        #expect(gate.isConnected)
        gate.disconnect()
        #expect(!gate.isConnected && vault.connection == nil)
    }

    /// The Keychain cannot be read while the phone is locked, so what was seen at launch may be wrong.
    @Test func looksForTheKeyAgainWhenAsked() async throws {
        let gate = gate(notion(blocks([todo("x")])))
        #expect(!gate.isConnected)
        #expect(await gate.verify() == nil)
        try vault.save(connection)
        #expect(await gate.verify() == .ready)
        #expect(gate.isConnected)
    }
}

/// A "Streaks" page: month pages, each holding its own database.
@MainActor struct NotionMonthPagesTests {
    private let root = "ffffffffffffffffffffffffffffffff"
    private let streaks = NotionConnection(key: "test-key", databaseID: "ffffffffffffffffffffffffffffffff")

    private func list(_ items: [String], next: String? = nil) -> (Int, String) { blocks(items, next: next) }

    private func month(_ id: String, _ title: String, created: String) -> String {
        #"{"id":"\#(id)","type":"child_page","has_children":true,"created_time":"\#(created)","child_page":{"title":"\#(title)"}}"#
    }

    private func database(_ id: String) -> String {
        #"{"id":"\#(id)","type":"child_database","has_children":false}"#
    }

    private func fake(_ months: [String]) -> FakeNotion {
        FakeNotion([
            "GET /v1/databases/\(root)": (400, "{}"),
            "GET /v1/blocks/\(root)/children?page_size=100": list(months),
            "GET /v1/blocks/dec/children?page_size=100": list([database("decdb"), database("decdb2")]),
            "GET /v1/blocks/nov/children?page_size=100": list([database("novdb")]),
            "GET /v1/databases/decdb": (200, #"{"data_sources":[{"id":"dec-source"}]}"#),
            "GET /v1/databases/decdb2": (404, "{}"),
            "GET /v1/databases/novdb": (200, #"{"data_sources":[{"id":"nov-source"}]}"#),
            "POST /v1/data_sources/dec-source/query": onePage,
            "POST /v1/data_sources/nov-source/query": noPage,
            "GET /v1/blocks/page/children?page_size=100": list([todo("Plan December")]),
        ])
    }

    private var months: [String] {
        [
            month("nov", "Nov'26", created: "2026-11-01T00:00:00.000Z"),
            month("dec", "Dec'26", created: "2026-10-01T00:00:00.000Z"),
        ]
    }

    @Test func findsTodaysEntryInThisMonthsDatabase() async {
        let notion = fake(months)
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .ready)
        // Only this month's page is opened.
        let paths = notion.requests.compactMap { $0.url?.path }
        #expect(!paths.contains("/v1/blocks/nov/children"))
    }

    @Test func monthPagesLaidOutInColumnsAreFound() async {
        let notion = fake([#"{"id":"cols","type":"column_list","has_children":true}"#])
        notion.replies["GET /v1/blocks/cols/children?page_size=100"] = list(months)
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .ready)
    }

    @Test func withoutAPageForThisMonthThereIsNoEntry() async {
        let notion = fake([month("nov", "Nov'26", created: "2026-11-01T00:00:00.000Z")])
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .noEntry)
    }

    @Test func monthPagesWithOtherNamesAreTriedNewestFirst() async {
        let notion = fake([
            month("nov", "Eleventh", created: "2026-11-01T00:00:00.000Z"),
            month("dec", "Twelfth", created: "2026-12-01T00:00:00.000Z"),
        ])
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .ready)
    }

    @Test func aPageWithNoDatabaseUnderItSaysSo() async {
        let notion = fake([])
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .noDatabase)
    }

    /// Sub-pages alone are not enough: writing in Notion could never lift the block.
    @Test func aPageWithSubPagesButNoDatabaseIsRefused() async {
        let notion = fake([month("other", "Old notes", created: "2026-11-01T00:00:00.000Z")])
        notion.replies["GET /v1/blocks/other/children?page_size=100"] = list([])
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .noDatabase)
    }

    @Test func aNewMonthPageWithoutItsDatabaseYetMeansNoEntry() async {
        let notion = fake(months)
        notion.replies["GET /v1/blocks/dec/children?page_size=100"] = list([])
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .noEntry)
    }

    @Test func aPageTheKeyCannotOpenStillSaysSo() async {
        let notion = FakeNotion([
            "GET /v1/databases/\(root)": (404, "{}"),
            "GET /v1/blocks/\(root)/children?page_size=100": (404, "{}"),
        ])
        #expect(await notion.client.check(streaks, day: "2026-12-07") == .noAccess)
    }

    @Test func theStreaksPageCanBeConnectedBeforeTodaysEntryExists() async {
        let vault = NotionVault(store: MemorySecretStore())
        let gate = NotionGate(vault: vault, client: fake(months).client)
        #expect(await gate.connect(key: "test-key", link: "https://app.notion.com/p/me/Streaks-\(root)") == nil)
        #expect(vault.connection == streaks)
    }
}

struct NotionDayTests {
    private let day = "2026-12-07"
    private let entry = (200, #"{"results":[{"id":"page","url":"https://www.notion.so/page"}],"has_more":false,"next_cursor":null}"#)

    private func item(_ id: String, _ text: String, done: Bool = false) -> String {
        #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"\#(text)"}],"checked":\#(done)}}"#
    }
    private func titled(_ type: String, _ id: String, _ text: String, children: Bool = false) -> String {
        #"{"id":"\#(id)","type":"\#(type)","has_children":\#(children),"\#(type)":{"rich_text":[{"plain_text":"\#(text)"}]}}"#
    }
    private func styled(_ id: String, _ parts: [(String, Bool)]) -> String {
        let text = parts.map { #"{"plain_text":"\#($0.0)","annotations":{"strikethrough":\#($0.1)}}"# }.joined(separator: ",")
        return #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[\#(text)],"checked":false}}"#
    }

    @Test func readsToDosWithTheirHeadingsAndTicks() async {
        let fake = notion(blocks([item("a", "Call the bank"), titled("heading_2", "h", "Work"),
                                  item("b", "Send it", done: true), item("c", "   ")]), query: entry)
        let read = await fake.client.read(connection, days: [day])
        #expect(read[day] == .page(DayPage(day: day, url: URL(string: "https://www.notion.so/page"), items: [
            ToDoItem(id: "a", text: "Call the bank", done: false, struck: false, heading: nil),
            ToDoItem(id: "b", text: "Send it", done: true, struck: false, heading: "Work")])))
    }

    @Test func aToggleNamesWhatIsInsideAndColumnsKeepTheName() async {
        let fake = notion(blocks([titled("toggle", "t", "Home", children: true),
                                  #"{"id":"cols","type":"column_list","has_children":true}"#], next: "more"), query: entry)
        fake.replies["GET /v1/blocks/t/children?page_size=100"] = blocks([item("a", "Water plants")])
        fake.replies["GET /v1/blocks/cols/children?page_size=100"] = blocks([item("b", "Read")])
        fake.replies["GET /v1/blocks/page/children?page_size=100&start_cursor=more"] = blocks([item("c", "Later")])
        guard case .page(let page) = await fake.client.read(connection, days: [day])[day] else {
            Issue.record("no page")
            return
        }
        #expect(page.items.map(\.heading) == ["Home", nil, nil])
        #expect(page.items.map(\.id) == ["a", "b", "c"])
    }

    @Test func aToggleInsideAColumnIsRead() async {
        let fake = notion(blocks([#"{"id":"cols","type":"column_list","has_children":true}"#]), query: entry)
        fake.replies["GET /v1/blocks/cols/children?page_size=100"] =
            blocks([#"{"id":"col","type":"column","has_children":true}"#])
        fake.replies["GET /v1/blocks/col/children?page_size=100"] = blocks([titled("toggle", "t", "Home", children: true)])
        fake.replies["GET /v1/blocks/t/children?page_size=100"] = blocks([item("a", "Water plants")])
        guard case .page(let page) = await fake.client.read(connection, days: [day])[day] else {
            Issue.record("no page")
            return
        }
        #expect(page.items.map(\.id) == ["a"] && page.items.first?.heading == "Home")
    }

    @Test func aSyncedCopyIsListedOnce() async {
        let fake = notion(
            blocks([item("a", "Call"), #"{"id":"copy","type":"synced_block","has_children":true}"#]), query: entry)
        fake.replies["GET /v1/blocks/copy/children?page_size=100"] = blocks([item("a", "Call")])
        guard case .page(let page) = await fake.client.read(connection, days: [day])[day] else {
            Issue.record("no page")
            return
        }
        #expect(page.items.map(\.id) == ["a"])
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

    @Test func struckToDosAreReadAsStruck() async {
        let fake = notion(blocks([styled("a", [("Old idea", true)]), styled("b", [("P1 ", false), ("Send it", true)]),
                                  styled("c", [("Call ", false), ("Bob", true)])]), query: entry)
        guard case .page(let page) = await fake.client.read(connection, days: [day])[day] else {
            Issue.record("no page")
            return
        }
        #expect(page.items.map(\.struck) == [true, true, false])
    }

    @Test func aDayOfOnlyStruckToDosIsNotWritten() async {
        let fake = notion(blocks([styled("a", [("Old idea", true)])]), query: entry)
        #expect(await fake.client.check(connection, day: day) == .noToDo)
    }
}
