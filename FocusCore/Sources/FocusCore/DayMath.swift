import Foundation

/// Dates kept as `YYYY-MM-DD`, moved by whole days in the phone's calendar and time zone.
enum DayMath {
    static func shift(_ day: String, by days: Int, calendar: Calendar) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        guard parts.count == 3,
            let date = gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)),
            let moved = gregorian.date(byAdding: .day, value: days, to: date)
        else { return day }
        return TodoRules.day(moved, calendar: calendar)
    }

    /// Whole days from `first` to `second`; negative when it is earlier.
    static func days(from first: String, to second: String, calendar: Calendar) -> Int {
        func date(_ day: String) -> Date? {
            let parts = day.split(separator: "-").compactMap { Int($0) }
            var gregorian = Calendar(identifier: .gregorian)
            gregorian.timeZone = calendar.timeZone
            return parts.count == 3
                ? gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) : nil
        }
        guard let a = date(first), let b = date(second) else { return 0 }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// The moment `minutes` after midnight on `day`.
    static func moment(_ day: String, minutes: Int, calendar: Calendar) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.date(
            from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: minutes / 60, minute: minutes % 60))
    }
}
