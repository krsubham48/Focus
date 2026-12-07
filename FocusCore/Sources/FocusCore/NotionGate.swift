import Foundation
import Observation

/// The Notion connection as the screens see it.
@MainActor
@Observable
public final class NotionGate {
    public private(set) var isConnected: Bool

    @ObservationIgnored private let vault: NotionVault
    @ObservationIgnored private let client: NotionClient
    /// Read each time, so that a change of time zone is followed.
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        vault: NotionVault, client: NotionClient, calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.vault = vault
        self.client = client
        currentCalendar = calendar
        self.clock = clock
        isConnected = vault.connection != nil
    }

    /// Nil when connected. Otherwise why not.
    public func connect(key: String, link: String) async -> String? {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return "Paste the access key." }
        guard let id = NotionLink.databaseID(from: link) else { return "That doesn't look like a Notion link." }
        let connection = NotionConnection(key: key, databaseID: id)
        let result = await client.check(connection, day: today)
        // Today's entry need not exist yet; the key and link only have to work.
        guard !result.allowsPIN else { return result.message }
        guard (try? vault.save(connection)) != nil else { return "The key couldn't be saved." }
        isConnected = true
        return nil
    }

    /// Nil when Notion is not connected.
    public func verify() async -> NotionResult? {
        // Read again each time: at launch on a locked phone the Keychain gives nothing.
        refresh()
        guard let connection = vault.connection else { return nil }
        return await client.check(connection, day: today)
    }

    /// The to-dos for those days, or nil when Notion is not connected.
    public func read(days: [String]) async -> [String: DayRead]? {
        refresh()
        guard let connection = vault.connection else { return nil }
        return await client.read(connection, days: days)
    }

    /// The linked page or database, to open it.
    public var rootURL: URL? {
        vault.connection.flatMap { URL(string: "https://www.notion.so/\($0.databaseID)") }
    }

    public func refresh() {
        let connected = vault.connection != nil
        if isConnected != connected { isConnected = connected }
    }

    public func disconnect() {
        vault.clear()
        isConnected = false
    }

    private var today: String {
        TodoRules.day(clock(), calendar: calendar)
    }
}
