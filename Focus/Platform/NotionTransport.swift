import FocusCore
import Foundation

extension NotionClient {
    /// The only network use in Focus. Nothing is cached and no cookies are kept.
    static let live = NotionClient { request in
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, response.statusCode)
    }

    #if DEBUG
    /// Screen tests never touch the network: "unreachable", "noToDo", "list" for a varied page,
    /// or anything else for one written to-do. Every date answers alike.
    static func standIn(_ mode: String?) -> NotionClient {
        NotionClient { request in
            if mode == "unreachable" { throw URLError(.notConnectedToInternet) }
            let path = request.url?.path ?? ""
            let body =
                if path.contains("/databases/") {
                    #"{"data_sources":[{"id":"source"}]}"#
                } else if path.hasSuffix("/query") {
                    #"{"results":[{"id":"page","url":"https://www.notion.so/page"}]}"#
                } else {
                    #"{"results":[\#(standInBlocks(mode))],"has_more":false}"#
                }
            return (Data(body.utf8), 200)
        }
    }

    private static func standInBlocks(_ mode: String?) -> String {
        func toDo(_ id: String, _ text: String, done: Bool = false, struck: Bool = false) -> String {
            let style = #"{"strikethrough":\#(struck)}"#
            let written = #"{"plain_text":"\#(text)","annotations":\#(style)}"#
            return #"{"id":"\#(id)","type":"to_do","has_children":false,"to_do":{"rich_text":[\#(written)],"checked":\#(done)}}"#
        }
        switch mode {
        case "noToDo":
            return ""
        case "list":
            let heading =
                #"{"id":"h","type":"heading_2","has_children":false,"heading_2":{"rich_text":[{"plain_text":"Work"}]}}"#
            return [
                toDo("a", "Call the bank"), toDo("b", "Which venue?"), heading,
                toDo("c", "P1 Send the proposal"), toDo("d", "Review the draft"),
                toDo("e", "File notes", done: true), toDo("f", "Old idea", struck: true),
            ].joined(separator: ",")
        default:
            return toDo("t", "x")
        }
    }
    #endif
}
