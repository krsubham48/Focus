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
    /// Toggles can hold to-dos; deeper than this is not looked at. Columns do not count: they are layout.
    private static let depthLimit = 3
    private static let layout: Set<String> = ["column_list", "column"]

    private let send: Transport

    public init(send: @escaping Transport) { self.send = send }

    public func check(_ connection: NotionConnection, day: String) async -> NotionResult {
        switch await read(connection, days: [day])[day] ?? .failed(.unreachable) {
        // A to-do struck out and never ticked is not a plan.
        case .page(let page): page.items.contains { $0.done || !$0.struck } ? .ready : .noToDo
        case .noEntry: .noEntry
        case .failed(let result): result
        }
    }

    /// The to-dos of each day asked for. Lookups are shared between the days.
    public func read(_ connection: NotionConnection, days: [String]) async -> [String: DayRead] {
        var lookup = Lookup()
        var results: [String: DayRead] = [:]
        var fault: NotionResult?
        for day in days {
            // A rejected key or no connection would fail every day the same way.
            if let fault {
                results[day] = .failed(fault)
                continue
            }
            let result = await read(connection, day: day, lookup: &lookup)
            results[day] = result
            if case .failed(let cause) = result, cause == .badKey || cause == .unreachable { fault = cause }
        }
        return results
    }

    /// What has been looked up already during one `read`.
    private struct Lookup {
        var isDatabase: Bool?
        var months: [String: [String]] = [:]
        var sources: [String: [String]] = [:]
    }

    private struct Entry: Decodable {
        let id: String
        let url: String?
    }

    private func read(_ connection: NotionConnection, day: String, lookup: inout Lookup) async -> DayRead {
        do {
            var found: [Entry] = []
            var readable = false
            var fault: NotionResult?
            for database in try await databases(connection, day: day, lookup: &lookup) {
                // A page can also hold databases that are not the daily one; those are passed over.
                do {
                    found += try await entries(connection, in: database, day: day, lookup: &lookup)
                    readable = true
                } catch let failure as Failure where [.noAccess, .noDateField].contains(failure.result) {
                    fault = failure.result
                }
            }
            guard !found.isEmpty else {
                if !readable, let fault { return .failed(fault) }
                return .noEntry
            }
            var items: [ToDoItem] = []
            var link: String?
            for entry in found {
                let toDos = try await toDos(connection, in: entry.id, heading: nil, depth: 1)
                if link == nil, !toDos.isEmpty { link = entry.url }
                items += toDos
            }
            let url = (link ?? found.first?.url).flatMap { URL(string: $0) }
            // A synced copy of a block carries the same ID as the original.
            var seen: Set<String> = []
            return .page(DayPage(day: day, url: url, items: items.filter { seen.insert($0.id).inserted }))
        } catch let failure as Failure {
            return .failed(failure.result)
        } catch {
            return .failed(.unreachable)
        }
    }

    /// The link is either one database, or a page with databases on it or on its month pages.
    private func databases(
        _ connection: NotionConnection, day: String, lookup: inout Lookup
    ) async throws -> [String] {
        let id = connection.databaseID
        if lookup.isDatabase == nil {
            do {
                let details: Database = try await ask(connection, "databases/\(id)", badRequest: .noAccess)
                lookup.isDatabase = true
                lookup.sources[id] = details.data_sources.map(\.id)
            } catch let failure as Failure where failure.result == .noAccess {
                // Not a database. Perhaps a page.
                lookup.isDatabase = false
            }
        }
        if lookup.isDatabase == true { return [id] }
        let month = String(day.prefix(7))
        if let known = lookup.months[month] { return known }
        let top = try await holdings(connection, of: id, depth: 1)
        var found: [String] = []
        let likely = Self.likely(top.pages, day: day)
        for page in likely {
            found += try await holdings(connection, of: page.id, depth: 1).databases
        }
        if found.isEmpty, top.databases.isEmpty {
            // This month's page may not have its database yet. Older ones show that the link is right.
            let tried = Set(likely.map(\.id))
            for page in Self.newest(top.pages) where !tried.contains(page.id) {
                found += try await holdings(connection, of: page.id, depth: 1).databases
            }
        }
        found += top.databases
        // Without any database, writing in Notion could never lift the block.
        guard !found.isEmpty else { throw Failure(result: .noDatabase) }
        lookup.months[month] = found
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
        return named.isEmpty ? newest(pages) : named
    }

    private static func newest(_ pages: [Subpage]) -> [Subpage] {
        Array(pages.sorted { $0.created > $1.created }.prefix(3))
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
                let isLayout = Self.layout.contains(block.type)
                if block.has_children, isLayout || depth < Self.depthLimit {
                    let nested = try await holdings(connection, of: block.id, depth: isLayout ? depth : depth + 1)
                    databases += nested.databases
                    pages += nested.pages
                }
            }
        }
        return (databases, pages)
    }

    /// The entries dated `day`.
    private func entries(
        _ connection: NotionConnection, in database: String, day: String, lookup: inout Lookup
    ) async throws -> [Entry] {
        if lookup.sources[database] == nil {
            let details: Database = try await ask(connection, "databases/\(database)", badRequest: .noAccess)
            lookup.sources[database] = details.data_sources.map(\.id)
        }
        let filter: [String: Any] = ["filter": ["property": "Date", "type": "date", "date": ["equals": day]]]
        var found: [Entry] = []
        for source in lookup.sources[database] ?? [] {
            let reply: Entries = try await ask(
                connection, "data_sources/\(source)/query",
                body: JSONSerialization.data(withJSONObject: filter), badRequest: .noDateField)
            found += reply.results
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

    /// Every to-do on a page in order, named by the heading or toggle above or around it.
    private func toDos(
        _ connection: NotionConnection, in id: String, heading: String?, depth: Int
    ) async throws -> [ToDoItem] {
        var current = heading
        var items: [ToDoItem] = []
        for block in try await children(connection, of: id) {
            // A linked page or database is not part of this day's body.
            if ["child_page", "child_database"].contains(block.type) { continue }
            let isHeading = block.type.hasPrefix("heading_")
            var inside = current
            if isHeading || block.type == "toggle" { inside = block.title ?? current }
            if block.type == "to_do", let item = block.item(heading: current) { items.append(item) }
            let isLayout = Self.layout.contains(block.type)
            if block.has_children, isLayout || depth < Self.depthLimit {
                items += try await toDos(
                    connection, in: block.id, heading: inside, depth: isLayout ? depth : depth + 1)
            } else if isHeading {
                // A plain heading names what follows it; a toggle heading only what it holds.
                current = inside
            }
        }
        return items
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
    private struct Entries: Decodable { let results: [Entry] }

    private struct Blocks: Decodable {
        struct Block: Decodable {
            struct Text: Decodable {
                struct Annotations: Decodable { let strikethrough: Bool? }
                let plain_text: String
                let annotations: Annotations?
            }
            struct Titled: Decodable { let rich_text: [Text] }
            struct ToDo: Decodable {
                let rich_text: [Text]
                let checked: Bool?
            }
            struct ChildPage: Decodable { let title: String }
            let id: String
            let type: String
            let created_time: String?
            let child_page: ChildPage?
            let has_children: Bool
            let to_do: ToDo?
            let heading_1: Titled?
            let heading_2: Titled?
            let heading_3: Titled?
            let toggle: Titled?

            /// What a heading or toggle says.
            var title: String? {
                let text = (heading_1 ?? heading_2 ?? heading_3 ?? toggle)?.rich_text.map(\.plain_text).joined()
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return text?.isEmpty == false ? text : nil
            }

            func item(heading: String?) -> ToDoItem? {
                guard let to_do else { return nil }
                let text = to_do.rich_text.map(\.plain_text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                return ToDoItem(
                    id: id, text: text, done: to_do.checked ?? false, struck: Self.isStruck(to_do.rich_text),
                    heading: heading)
            }

            /// Every letter and digit struck through. A priority tag in front may be left unstruck.
            private static func isStruck(_ parts: [Text]) -> Bool {
                let marked = parts.flatMap { part in
                    part.plain_text.map { (letter: $0, struck: part.annotations?.strikethrough ?? false) }
                }
                let whole = String(marked.map(\.letter))
                let tag = PriorityTag.split(whole).map { whole.count - $0.rest.count } ?? 0
                let words = marked.dropFirst(tag).filter { $0.letter.isLetter || $0.letter.isNumber }
                return !words.isEmpty && words.allSatisfy(\.struck)
            }
        }
        let results: [Block]
        let has_more: Bool
        let next_cursor: String?
    }
}
