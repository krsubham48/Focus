import Foundation

extension BlockStateStore {
    /// True only when the file was read and says no session is still running.
    public func isOver(now: Date) -> Bool {
        do {
            return BlockingRules.shouldClear(now: now, sessionEnd: try read())
        } catch {
            return false
        }
    }
}
