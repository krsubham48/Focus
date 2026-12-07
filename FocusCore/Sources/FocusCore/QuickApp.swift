import Foundation

/// The apps offered on the countdown screen, in grid order.
public enum QuickApp: String, CaseIterable, Identifiable, Sendable {
    case phone, messages, whatsApp, safari, camera, spotify, notion

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .phone: "Phone"
        case .messages: "Messages"
        case .whatsApp: "WhatsApp"
        case .safari: "Browser"
        case .camera: "Camera"
        case .spotify: "Spotify"
        case .notion: "Notion"
        }
    }

    public var symbol: String {
        switch self {
        case .phone: "phone.fill"
        case .messages: "message.fill"
        case .whatsApp: "phone.bubble.fill"
        case .safari: "safari.fill"
        case .camera: "camera.fill"
        case .spotify: "music.note"
        case .notion: "note.text"
        }
    }

    /// Phone and Camera have no public link, so Focus provides them itself.
    public var opensInsideFocus: Bool { self == .phone || self == .camera }

    /// Links to try in order. Only public ones, so the app passes review.
    public var urls: [URL] {
        let links: [String] =
            switch self {
            case .phone, .camera: []
            case .messages: ["sms:"]
            case .whatsApp: ["whatsapp://"]
            case .safari: ["https://www.google.com/"]
            case .spotify: ["spotify://"]
            case .notion: ["notion://"]
            }
        return links.compactMap { URL(string: $0) }
    }

    public var failureMessage: String {
        switch self {
        case .whatsApp, .spotify, .notion: "\(title) isn't installed."
        default: "\(title) couldn't be opened."
        }
    }
}
