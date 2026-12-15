import Foundation

/// Dates are kept as `YYYY-MM-DD`; this is how they read.
enum DayLabel {
    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    static func long(_ day: String) -> String {
        date(day)?.formatted(.dateTime.weekday(.wide).day().month(.wide).year()) ?? day
    }
}
