import Foundation

/// The user's own access key, and the database or page that holds their daily entries.
public struct NotionConnection: Codable, Equatable, Sendable {
    public let key: String
    public let databaseID: String

    public init(key: String, databaseID: String) {
        self.key = key
        self.databaseID = databaseID
    }
}

/// Kept in the Keychain in the app.
public struct NotionVault: Sendable {
    private let store: any SecretStore

    public init(store: any SecretStore) { self.store = store }

    public var connection: NotionConnection? {
        store.read().flatMap { try? JSONDecoder().decode(NotionConnection.self, from: $0) }
    }

    public func save(_ connection: NotionConnection) throws {
        try store.write(try JSONEncoder().encode(connection))
    }

    public func clear() { store.delete() }
}

public enum NotionLink {
    /// The 32-character ID at the end of a database link's path, or typed on its own.
    public static func databaseID(from text: String) -> String? {
        let path = text.trimmingCharacters(in: .whitespacesAndNewlines).prefix { $0 != "?" && $0 != "#" }
        guard let last = path.split(separator: "/").last else { return nil }
        let compact = last.replacingOccurrences(of: "-", with: "")
        let id = String(compact.suffix(32)).lowercased()
        return id.count == 32 && id.allSatisfy(\.isHexDigit) ? id : nil
    }
}

public enum NotionResult: Equatable, Sendable {
    case ready, noEntry, noToDo
    case badKey, noAccess, noDatabase, noDateField, unreachable

    /// Faults that writing a to-do cannot fix, so the PIN may unblock.
    public var allowsPIN: Bool {
        switch self {
        case .ready, .noEntry, .noToDo: false
        case .badKey, .noAccess, .noDatabase, .noDateField, .unreachable: true
        }
    }

    public var message: String {
        switch self {
        case .ready: "Your to-dos are there."
        case .noEntry: "There's no Notion entry dated today yet."
        case .noToDo: "Today's entry has no to-do yet. Add at least one in the page."
        case .badKey: "Notion didn't accept the access key."
        case .noAccess: "The access key can't open that link. Check the link and that it is shared."
        case .noDatabase: "No database found there. Copy the link of the page that holds your months."
        case .noDateField: "That database has no date field called Date."
        case .unreachable: "Notion couldn't be reached. Check your connection."
        }
    }
}

/// Asks Notion whether today's entry has a to-do. Reads only; keeps nothing.
public struct NotionClient: Sendable {
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)

    private static let version = "2026-03-11"
    /// Toggles and columns can hold to-dos; deeper than this is not looked at.
    private static let depthLimit = 3

    private let send: Transport

    public init(send: @escaping Transport) { self.send = send }

    public func check(_ connection: NotionConnection, day: String) async -> NotionResult {
        do {
            var found = false
            var readable = false
            var fault: NotionResult?
            for database in try await databases(connection, day: day) {
                // A page can also hold databases that are not the daily one; those are passed over.
                do {
                    for entry in try await entries(connection, in: database, day: day) {
                        found = true
                        if try await hasToDo(connection, in: entry, depth: 1) { return .ready }
                    }
                    readable = true
                } catch let failure as Failure where [.noAccess, .noDateField].contains(failure.result) {
                    fault = failure.result
                }
            }
            if found { return .noToDo }
            if !readable, let fault { return fault }
            return .noEntry
        } catch let failure as Failure {
            return failure.result
        } catch {
            return .unreachable
        }
    }

    /// The link is either one database, or a page with databases on it or on its month pages.
    private func databases(_ connection: NotionConnection, day: String) async throws -> [String] {
        let id = connection.databaseID
        do {
            let _: Database = try await ask(connection, "databases/\(id)", badRequest: .noAccess)
            return [id]
        } catch let failure as Failure where failure.result == .noAccess {
            // Not a database. Perhaps a page.
        }
        let top = try await holdings(connection, of: id, depth: 1)
        var found: [String] = []
        for page in Self.likely(top.pages, day: day) {
            found += try await holdings(connection, of: page.id, depth: 1).databases
        }
        found += top.databases
        guard !found.isEmpty || !top.pages.isEmpty else { throw Failure(result: .noDatabase) }
        return found
    }

    private struct Subpage {
        let id: String
        let title: String
        let created: String
    }

    /// This month's page by its name ("Dec'26", "December 2026"), or else the newest few.
    private static func likely(_ pages: [Subpage], day: String) -> [Subpage] {
        let names = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        let parts = day.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), names.indices.contains(month - 1) else { return [] }
        let year = parts[0].suffix(2)
        let named = pages.filter {
            let title = $0.title.lowercased()
            return title.contains(names[month - 1]) && title.contains(year)
        }
        return named.isEmpty ? Array(pages.sorted { $0.created > $1.created }.prefix(3)) : named
    }

    /// The databases and pages directly on a page, including those set out in columns or toggles.
    private func holdings(
        _ connection: NotionConnection, of id: String, depth: Int
    ) async throws -> (databases: [String], pages: [Subpage]) {
        var databases: [String] = []
        var pages: [Subpage] = []
        for block in try await children(connection, of: id) {
            switch block.type {
            case "child_database":
                databases.append(block.id)
            case "child_page":
                pages.append(
                    Subpage(id: block.id, title: block.child_page?.title ?? "", created: block.created_time ?? ""))
            default:
                if block.has_children, depth < Self.depthLimit {
                    let nested = try await holdings(connection, of: block.id, depth: depth + 1)
                    databases += nested.databases
                    pages += nested.pages
                }
            }
        }
        return (databases, pages)
    }

    /// The IDs of the entries dated `day`.
    private func entries(_ connection: NotionConnection, in database: String, day: String) async throws -> [String] {
        let details: Database = try await ask(connection, "databases/\(database)", badRequest: .noAccess)
        let filter: [String: Any] = ["filter": ["property": "Date", "type": "date", "date": ["equals": day]]]
        var found: [String] = []
        for source in details.data_sources {
            let reply: Entries = try await ask(
                connection, "data_sources/\(source.id)/query",
                body: JSONSerialization.data(withJSONObject: filter), badRequest: .noDateField)
            found += reply.results.map(\.id)
        }
        return found
    }

    private func children(_ connection: NotionConnection, of id: String) async throws -> [Blocks.Block] {
        var all: [Blocks.Block] = []
        var cursor: String?
        repeat {
            var query = [URLQueryItem(name: "page_size", value: "100")]
            if let cursor { query.append(URLQueryItem(name: "start_cursor", value: cursor)) }
            let page: Blocks = try await ask(connection, "blocks/\(id)/children", query: query)
            all += page.results
            cursor = page.has_more ? page.next_cursor : nil
        } while cursor != nil
        return all
    }

    private func hasToDo(_ connection: NotionConnection, in id: String, depth: Int) async throws -> Bool {
        for block in try await children(connection, of: id) {
            let text = block.to_do?.rich_text.map(\.plain_text).joined() ?? ""
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
            // A linked page or database is not part of this day's body.
            let nested = block.has_children && !["child_page", "child_database"].contains(block.type)
            if nested, depth < Self.depthLimit, try await hasToDo(connection, in: block.id, depth: depth + 1) {
                return true
            }
        }
        return false
    }

    private func ask<Reply: Decodable>(
        _ connection: NotionConnection, _ path: String, query: [URLQueryItem] = [], body: Data? = nil,
        badRequest: NotionResult = .unreachable
    ) async throws -> Reply {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.notion.com"
        components.path = "/v1/\(path)"
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { throw Failure(result: .unreachable) }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = body == nil ? "GET" : "POST"
        request.httpBody = body
        request.setValue("Bearer \(connection.key)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.version, forHTTPHeaderField: "Notion-Version")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, status) = try await send(request)
        switch status {
        case 200: return try JSONDecoder().decode(Reply.self, from: data)
        case 400: throw Failure(result: badRequest)
        case 401: throw Failure(result: .badKey)
        case 403, 404: throw Failure(result: .noAccess)
        default: throw Failure(result: .unreachable)
        }
    }

    private struct Failure: Error { let result: NotionResult }

    private struct Item: Decodable { let id: String }
    private struct Database: Decodable { let data_sources: [Item] }
    private struct Entries: Decodable { let results: [Item] }

    private struct Blocks: Decodable {
        struct Block: Decodable {
            struct ToDo: Decodable {
                struct Text: Decodable { let plain_text: String }
                let rich_text: [Text]
            }
            struct ChildPage: Decodable { let title: String }
            let id: String
            let type: String
            let created_time: String?
            let child_page: ChildPage?
            let has_children: Bool
            let to_do: ToDo?
        }
        let results: [Block]
        let has_more: Bool
        let next_cursor: String?
    }
}
