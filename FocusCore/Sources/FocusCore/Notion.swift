import Foundation

/// The user's own access key and the database that holds their daily entries.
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
    case badKey, noAccess, noDateField, unreachable

    /// Faults that writing a to-do cannot fix, so the PIN may unblock.
    public var allowsPIN: Bool {
        switch self {
        case .ready, .noEntry, .noToDo: false
        case .badKey, .noAccess, .noDateField, .unreachable: true
        }
    }

    public var message: String {
        switch self {
        case .ready: "Your to-dos are there."
        case .noEntry: "There's no Notion entry dated today yet."
        case .noToDo: "Today's entry has no to-do yet. Add at least one in the page."
        case .badKey: "Notion didn't accept the access key."
        case .noAccess: "The access key can't open that database. Check the link and that it is shared."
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
            let database: Database = try await ask(
                connection, "databases/\(connection.databaseID)", badRequest: .noAccess)
            var found = false
            for source in database.data_sources {
                let filter: [String: Any] = [
                    "filter": ["property": "Date", "type": "date", "date": ["equals": day]]
                ]
                let entries: Entries = try await ask(
                    connection, "data_sources/\(source.id)/query",
                    body: JSONSerialization.data(withJSONObject: filter), badRequest: .noDateField)
                for entry in entries.results {
                    found = true
                    if try await hasToDo(connection, in: entry.id, depth: 1) { return .ready }
                }
            }
            return found ? .noToDo : .noEntry
        } catch let failure as Failure {
            return failure.result
        } catch {
            return .unreachable
        }
    }

    private func hasToDo(_ connection: NotionConnection, in id: String, depth: Int) async throws -> Bool {
        var cursor: String?
        repeat {
            var query = [URLQueryItem(name: "page_size", value: "100")]
            if let cursor { query.append(URLQueryItem(name: "start_cursor", value: cursor)) }
            let page: Blocks = try await ask(connection, "blocks/\(id)/children", query: query)
            for block in page.results {
                let text = block.to_do?.rich_text.map(\.plain_text).joined() ?? ""
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
                // A linked page or database is not part of this day's body.
                let nested = block.has_children && !["child_page", "child_database"].contains(block.type)
                if nested, depth < Self.depthLimit,
                    try await hasToDo(connection, in: block.id, depth: depth + 1)
                {
                    return true
                }
            }
            cursor = page.has_more ? page.next_cursor : nil
        } while cursor != nil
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
            let id: String
            let type: String
            let has_children: Bool
            let to_do: ToDo?
        }
        let results: [Block]
        let has_more: Bool
        let next_cursor: String?
    }
}
