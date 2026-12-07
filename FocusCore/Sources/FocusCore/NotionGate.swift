import Foundation
import Observation

/// The Notion connection as the screens see it.
@MainActor
@Observable
public final class NotionGate {
    public private(set) var isConnected: Bool

    @ObservationIgnored private let vault: NotionVault
    @ObservationIgnored private let client: NotionClient
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    public init(
        vault: NotionVault, client: NotionClient, calendar: Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.vault = vault
        self.client = client
        self.calendar = calendar
        self.clock = clock
        isConnected = vault.connection != nil
    }

    /// Nil when connected. Otherwise why not.
    public func connect(key: String, link: String) async -> String? {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return "Paste the access key." }
        guard let id = NotionLink.databaseID(from: link) else { return "That doesn't look like a database link." }
        let connection = NotionConnection(key: key, databaseID: id)
        let result = await client.check(connection, day: today)
        // Today's entry need not exist yet; the key and database only have to work.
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

    public func refresh() {
        let connected = vault.connection != nil
        if isConnected != connected { isConnected = connected }
    }

    public func disconnect() {
        vault.clear()
        isConnected = false
    }

    /// The date as Notion writes it, in the phone's time zone.
    private var today: String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return TodoRules.day(clock(), calendar: gregorian)
    }
}
