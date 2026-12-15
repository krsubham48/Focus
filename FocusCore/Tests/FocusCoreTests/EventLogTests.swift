import Foundation
import Testing

@testable import FocusCore

struct EventLogTests {
    private let zone = TimeZone(identifier: "Asia/Kolkata")!

    private func log(limit: Int = 40) -> EventLog {
        EventLog(url: URL.temporaryDirectory.appending(path: "log-\(UUID().uuidString)/events.log"), limit: limit)
    }

    private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute, second: second))!
    }

    @Test func aMissingFileHasNoLines() {
        #expect(log().lines().isEmpty)
    }

    @Test func linesKeepTheirOrderAndStartWithTheTime() {
        let log = log()
        log.add("timer started", at: at(9), timeZone: zone)
        log.add("blocked", at: at(9, 0, 2), timeZone: zone)
        #expect(log.lines() == ["2026-12-09 09:00:00 timer started", "2026-12-09 09:00:02 blocked"])
    }

    @Test func onlyTheNewestLinesAreKept() {
        let log = log(limit: 3)
        for minute in 0..<5 { log.add("event \(minute)", at: at(9, minute), timeZone: zone) }
        #expect(log.lines().map { String($0.suffix(7)) } == ["event 2", "event 3", "event 4"])
    }

    @Test func theSameThingTwiceInARowIsWrittenOnce() {
        let log = log()
        log.add("not blocked: no allowed apps", at: at(9), timeZone: zone)
        log.add("not blocked: no allowed apps", at: at(9, 5), timeZone: zone)
        log.add("blocked", at: at(9, 6), timeZone: zone)
        log.add("not blocked: no allowed apps", at: at(9, 7), timeZone: zone)
        #expect(log.lines().count == 3)
        #expect(log.lines()[0].hasPrefix("2026-12-09 09:00:00"))
    }
}
