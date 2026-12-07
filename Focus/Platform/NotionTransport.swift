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
    /// Screen tests never touch the network: "unreachable", "noToDo", or anything else for a written to-do.
    static func standIn(_ mode: String?) -> NotionClient {
        NotionClient { request in
            if mode == "unreachable" { throw URLError(.notConnectedToInternet) }
            let path = request.url?.path ?? ""
            let body =
                if path.contains("/databases/") {
                    #"{"data_sources":[{"id":"source"}]}"#
                } else if path.hasSuffix("/query") {
                    #"{"results":[{"id":"page"}]}"#
                } else if mode == "noToDo" {
                    #"{"results":[],"has_more":false}"#
                } else {
                    #"{"results":[{"id":"t","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"x"}]}}],"has_more":false}"#
                }
            return (Data(body.utf8), 200)
        }
    }
    #endif
}
