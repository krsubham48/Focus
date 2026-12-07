import Foundation
import Testing

@testable import FocusCore

/// Answers by "METHOD path", and remembers what was asked.
private final class FakeNotion: @unchecked Sendable {
    var replies: [String: (Int, String)]
    var requests: [URLRequest] = []

    init(_ replies: [String: (Int, String)]) { self.replies = replies }

    var client: NotionClient {
        NotionClient { [self] request in
            requests.append(request)
            let url = request.url!
            let key = "\(request.httpMethod!) \(url.path)" + (url.query.map { "?\($0)" } ?? "")
            guard let (status, body) = replies[key] else { throw URLError(.notConnectedToInternet) }
            return (Data(body.utf8), status)
        }
    }
}

private let database = "0123456789abcdef0123456789abcdef"
private let connection = NotionConnection(key: "test-key", databaseID: database)

private let databaseReply = (200, #"{"data_sources":[{"id":"source"}]}"#)
private let onePage = (200, #"{"results":[{"id":"page"}],"has_more":false,"next_cursor":null}"#)
private let noPage = (200, #"{"results":[],"has_more":false,"next_cursor":null}"#)

private func todo(_ text: String) -> String {
    #"{"id":"t","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"\#(text)"}],"checked":false}}"#
}

private func blocks(_ items: [String], next: String? = nil) -> (Int, String) {
    let cursor = next.map { "\"\($0)\"" } ?? "null"
    return (200, "{\"results\":[\(items.joined(separator: ","))],\"has_more\":\(next != nil),\"next_cursor\":\(cursor)}")
}

private func notion(_ page: (Int, String), query: (Int, String) = onePage) -> FakeNotion {
    FakeNotion([
        "GET /v1/databases/\(database)": databaseReply,
        "POST /v1/data_sources/source/query": query,
        "GET /v1/blocks/page/children?page_size=100": page,
    ])
}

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
        let allowed: [NotionResult] = [.badKey, .noAccess, .noDateField, .unreachable]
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
        var calendar = Calendar(identifier: .buddhist)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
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
        #expect(await gate.connect(key: "k", link: "hello") == "That doesn't look like a database link.")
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
