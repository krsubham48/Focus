import Foundation

/// How far a day's list got. Dropped to-dos are left out.
public struct DayCount: Codable, Equatable, Sendable {
    public let done: Int
    public let total: Int

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }
}

public struct ReminderSettings: Codable, Equatable, Sendable {
    public var on: Bool
    /// Minutes after midnight: start the top to-do, check the important ones, plan tomorrow.
    public var times: [Int]

    public init(on: Bool = true, times: [Int] = [11 * 60, 16 * 60, 21 * 60]) {
        self.on = on
        self.times = times
    }
}

/// What Focus keeps about the to-dos. Nothing of it goes anywhere.
public struct ToDoData: Codable, Equatable, Sendable {
    /// The last list read, for one date.
    public var page: DayPage?
    public var readAt: Date?
    public var plannedAt: Date?
    /// The date after today, once it was seen to have a to-do.
    public var plannedAhead: String?
    public var marks: [String: PriorityMark] = [:]
    /// Minutes, by to-do ID.
    public var estimates: [String: Int] = [:]
    /// A to-do picked by hand to do next; "" for none.
    public var chosen: String?
    /// By date.
    public var counts: [String: DayCount] = [:]
    /// The list as last read for each date, for looking back. By date.
    public var snapshots: [String: DayPage] = [:]
    public var reminders = ReminderSettings()

    public init() {}

    /// Every field is optional in the file, so a newer build keeps older data.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        page = try values.decodeIfPresent(DayPage.self, forKey: .page)
        readAt = try values.decodeIfPresent(Date.self, forKey: .readAt)
        plannedAt = try values.decodeIfPresent(Date.self, forKey: .plannedAt)
        plannedAhead = try values.decodeIfPresent(String.self, forKey: .plannedAhead)
        marks = try values.decodeIfPresent([String: PriorityMark].self, forKey: .marks) ?? [:]
        estimates = try values.decodeIfPresent([String: Int].self, forKey: .estimates) ?? [:]
        chosen = try values.decodeIfPresent(String.self, forKey: .chosen)
        counts = try values.decodeIfPresent([String: DayCount].self, forKey: .counts) ?? [:]
        snapshots = try values.decodeIfPresent([String: DayPage].self, forKey: .snapshots) ?? [:]
        reminders = try values.decodeIfPresent(ReminderSettings.self, forKey: .reminders) ?? ReminderSettings()
    }
}

public struct ToDoStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// Empty when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> ToDoData {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return ToDoData()
        }
        return try JSONDecoder().decode(ToDoData.self, from: data)
    }

    public func save(_ data: ToDoData) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(data).write(to: url, options: .atomic)
    }
}
