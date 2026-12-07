import Foundation
import Testing
@testable import FocusCore

@Suite struct BlockLiftTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let store = BlockStateStore(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/block.json"))

    @Test func noSessionAndAFinishedSessionAreOver() throws {
        #expect(store.isOver(now: now))
        try store.save(sessionEnd: nil)
        #expect(store.isOver(now: now))
        try store.save(sessionEnd: now)
        #expect(store.isOver(now: now))
    }

    @Test func aRunningSessionIsNotOver() throws {
        try store.save(sessionEnd: now + 600)
        #expect(!store.isOver(now: now))
    }

    @Test func theBlockedScreenCanReadTheToDo() throws {
        try store.save(sessionEnd: now + 600, task: "Send it")
        #expect(store.task() == "Send it")
        try store.save(sessionEnd: nil)
        #expect(store.task() == nil)
    }

    @Test func anUnreadableFileIsNotOver() throws {
        try store.save(sessionEnd: now)
        try Data("nonsense".utf8).write(to: store.url)
        #expect(!store.isOver(now: now))
    }
}
