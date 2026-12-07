import Foundation

@testable import FocusCore

/// Answers by "METHOD path", and remembers what was asked.
final class FakeNotion: @unchecked Sendable {
    var replies: [String: (Int, String)]
    var requests: [URLRequest] = []
    /// A query whose body names one of these days gets that answer instead.
    var byDay: [String: (Int, String)] = [:]

    init(_ replies: [String: (Int, String)]) { self.replies = replies }

    var client: NotionClient {
        NotionClient { [self] request in
            requests.append(request)
            if let body = request.httpBody,
                let match = byDay.first(where: { String(decoding: body, as: UTF8.self).contains($0.key) })
            {
                return (Data(match.value.1.utf8), match.value.0)
            }
            let url = request.url!
            let key = "\(request.httpMethod!) \(url.path)" + (url.query.map { "?\($0)" } ?? "")
            guard let (status, body) = replies[key] else { throw URLError(.notConnectedToInternet) }
            return (Data(body.utf8), status)
        }
    }
}

let database = "0123456789abcdef0123456789abcdef"
let connection = NotionConnection(key: "test-key", databaseID: database)

let databaseReply = (200, #"{"data_sources":[{"id":"source"}]}"#)
let onePage = (200, #"{"results":[{"id":"page"}],"has_more":false,"next_cursor":null}"#)
let noPage = (200, #"{"results":[],"has_more":false,"next_cursor":null}"#)

func todo(_ text: String) -> String {
    #"{"id":"t","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"\#(text)"}],"checked":false}}"#
}

func blocks(_ items: [String], next: String? = nil) -> (Int, String) {
    let cursor = next.map { "\"\($0)\"" } ?? "null"
    return (200, "{\"results\":[\(items.joined(separator: ","))],\"has_more\":\(next != nil),\"next_cursor\":\(cursor)}")
}

func notion(_ page: (Int, String), query: (Int, String) = onePage) -> FakeNotion {
    FakeNotion([
        "GET /v1/databases/\(database)": databaseReply,
        "POST /v1/data_sources/source/query": query,
        "GET /v1/blocks/page/children?page_size=100": page,
    ])
}
