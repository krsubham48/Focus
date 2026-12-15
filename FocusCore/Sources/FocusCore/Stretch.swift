import Foundation

public enum StretchCategory: String, Codable, CaseIterable, Sendable {
    case social, explore, body, kindness, mind

    public var title: String {
        switch self {
        case .social: "Social"
        case .explore: "Explore"
        case .body: "Body"
        case .kindness: "Kindness"
        case .mind: "Mind"
        }
    }

    public var symbol: String {
        switch self {
        case .social: "bubble.left.and.bubble.right.fill"
        case .explore: "map.fill"
        case .body: "figure.walk"
        case .kindness: "heart.fill"
        case .mind: "brain.head.profile"
        }
    }
}

/// A small, slightly uncomfortable thing to do today.
public struct Stretch: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let text: String
    public let category: StretchCategory
    /// 1 is easy, 3 is a real stretch.
    public let level: Int
}

public enum StretchLibrary {
    public static func stretch(id: String) -> Stretch? { all.first { $0.id == id } }

    private static func s(_ id: Int, _ level: Int, _ category: StretchCategory, _ text: String) -> Stretch {
        Stretch(id: "s\(String(format: "%02d", id))", text: text, category: category, level: level)
    }

    public static let all: [Stretch] = [
        // Level 1: easy, but not nothing.
        s(1, 1, .social, "Say good morning to someone you pass today, and mean it."),
        s(2, 1, .social, "Ask one person how their day is going, and listen to the whole answer."),
        s(3, 1, .social, "Thank someone for something small, out loud."),
        s(4, 1, .explore, "Take a different way to somewhere you go often."),
        s(5, 1, .explore, "Try a food or a drink you have never had."),
        s(6, 1, .explore, "Sit somewhere different from your usual spot today."),
        s(7, 1, .explore, "Listen to one whole song from a kind of music you never play."),
        s(8, 1, .body, "Take a ten minute walk without your phone."),
        s(9, 1, .body, "Stand up and stretch for two minutes every hour you work."),
        s(10, 1, .body, "Drink a full glass of water before anything else this morning."),
        s(11, 1, .kindness, "Send someone a message telling them one thing you appreciate about them."),
        s(12, 1, .kindness, "Give a genuine compliment to someone today."),
        s(13, 1, .kindness, "Offer help to someone without being asked."),
        s(14, 1, .mind, "Write down three things you are proud of from this month."),
        s(15, 1, .mind, "Sit in silence for five minutes, doing nothing."),
        s(16, 1, .mind, "Put your phone in another room for your next meal."),
        // Level 2: a clear step out of the usual.
        s(17, 2, .social, "Start a conversation with someone you do not know."),
        s(18, 2, .social, "Call, do not text, someone you have not spoken to in a month."),
        s(19, 2, .social, "Ask someone for their advice on something, and really use it."),
        s(20, 2, .social, "Introduce yourself to a neighbour you have not met."),
        s(21, 2, .explore, "Visit a place nearby that you have never been to."),
        s(22, 2, .explore, "Take a walk and turn where you would not normally turn, until you are somewhere new."),
        s(23, 2, .explore, "Eat lunch somewhere you have never eaten."),
        s(24, 2, .explore, "Use your other hand for small tasks today."),
        s(25, 2, .explore, "Read ten pages about something far from your usual interests."),
        s(26, 2, .body, "Do ten minutes of exercise you do not normally do."),
        s(27, 2, .body, "Take the stairs every time today."),
        s(28, 2, .body, "Finish your shower with thirty seconds of cold water."),
        s(29, 2, .kindness, "Write a proper thank-you note to someone who helped you, and send it."),
        s(30, 2, .kindness, "Pay for something small for the next person, or do an equal kindness."),
        s(31, 2, .kindness, "Forgive something small and let it go; write one line about it."),
        s(32, 2, .mind, "Say no to something you would say yes to out of habit."),
        s(33, 2, .mind, "Say yes to something you would usually decline, if it is safe and kind."),
        s(34, 2, .mind, "Spend fifteen minutes on something you are bad at."),
        s(35, 2, .mind, "Write down a fear and one tiny step towards it."),
        // Level 3: a real stretch.
        s(36, 3, .social, "Give a specific, genuine compliment to three different people today."),
        s(37, 3, .social, "Politely ask for something you would normally be too shy to ask for."),
        s(38, 3, .social, "Invite someone you barely know for a coffee or a walk."),
        s(39, 3, .social, "Share an opinion you would normally keep to yourself, kindly."),
        s(40, 3, .explore, "Go somewhere new on your own and stay for an hour."),
        s(41, 3, .explore, "Start the first lesson of something you have never done, today."),
        s(42, 3, .explore, "Change your whole morning routine, in a different order, for one day."),
        s(43, 3, .body, "Do something physically hard that you have been avoiding: a tough run, a new class."),
        s(44, 3, .body, "Go two hours without your phone."),
        s(45, 3, .kindness, "Do one kindness for someone and do not tell them it was you."),
        s(46, 3, .kindness, "Reach out to someone you have fallen out with, with no demands."),
        s(47, 3, .kindness, "Tell someone how they have made your life better."),
        s(48, 3, .mind, "Do the thing you have put off for weeks, for just twenty minutes, now."),
        s(49, 3, .mind, "Spend an evening without any screens."),
        s(50, 3, .mind, "Say something in front of other people: a toast, a question in a meeting, a story."),
    ]
}

public enum StretchPicker {
    /// How many days a stretch is kept from coming back.
    static let freshDays = 30
    private static let firstLevelUp = 7
    private static let secondLevelUp = 14

    /// 1 at the start; 2 after 7 done; 3 after 14.
    public static func level(completed: Int) -> Int {
        completed >= secondLevelUp ? 3 : completed >= firstLevelUp ? 2 : 1
    }

    /// The same for the same inputs, so the stretch does not change every time the app opens.
    public static func pick(
        day: String, level: Int, recent: [(day: String, id: String)], yesterdayCategory: StretchCategory?,
        alsoExcluding shown: [String]
    ) -> Stretch {
        let pool = StretchLibrary.all.filter { $0.level <= level }.sorted { $0.id < $1.id }
        let cutoff = Self.day(day, minus: freshDays)
        let recentIDs = Set(recent.filter { $0.day >= cutoff && $0.day < day }.map(\.id))
        let shownIDs = Set(shown)
        let stages: [[Stretch]] = [
            pool.filter { !recentIDs.contains($0.id) && !shownIDs.contains($0.id) && $0.category != yesterdayCategory },
            pool.filter { !recentIDs.contains($0.id) && !shownIDs.contains($0.id) },
            pool.filter { !shownIDs.contains($0.id) },
            pool,
        ]
        let choices = stages.first { !$0.isEmpty } ?? pool
        let seed = hash("\(day)|\(shown.joined(separator: ","))")
        return choices[Int(seed % UInt64(choices.count))]
    }

    /// FNV-1a: the same on every run and every phone, unlike Swift's own hashing.
    private static func hash(_ text: String) -> UInt64 {
        var value: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            value ^= UInt64(byte)
            value = value &* 0x0000_0100_0000_01b3
        }
        return value
    }

    private static func day(_ day: String, minus days: Int) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        guard parts.count == 3, let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
            let earlier = calendar.date(byAdding: .day, value: -days, to: date)
        else { return day }
        let result = calendar.dateComponents([.year, .month, .day], from: earlier)
        return String(format: "%04d-%02d-%02d", result.year ?? 0, result.month ?? 0, result.day ?? 0)
    }
}
