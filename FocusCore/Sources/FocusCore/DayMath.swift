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
}
