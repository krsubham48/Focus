import FamilyControls
import FocusCore

/// What the setup screens need. The Simulator cannot do Screen Time, so tests use a stand-in.
@MainActor protocol BlockingSetup: AnyObject {
    var hasAccess: Bool { get }
    var isReady: Bool { get }
    var essentials: FamilyActivitySelection { get }
    var others: FamilyActivitySelection { get }
    var essentialsLocked: Bool { get }
    func refresh()
    func requestAccess() async -> Bool
    func save(essentials: FamilyActivitySelection, others: FamilyActivitySelection)
}

#if DEBUG
/// Screen Time cannot work in the Simulator. Stands for access not given (nil), essentials already chosen
/// ("locked"), or blocking fully set up ("on").
final class StandInSetup: BlockingSetup {
    let hasAccess: Bool
    let essentialsLocked: Bool
    let isReady: Bool
    let essentials = FamilyActivitySelection(includeEntireCategory: true)
    let others = FamilyActivitySelection(includeEntireCategory: true)

    init(_ mode: String?) {
        hasAccess = mode != nil
        essentialsLocked = mode != nil
        isReady = mode == "on"
    }

    func refresh() {}
    func requestAccess() async -> Bool { false }
    func save(essentials: FamilyActivitySelection, others: FamilyActivitySelection) {}
}

final class StandInDayGate: DayGating {
    func schedule(enabled: Bool) {}
    func setBlocked(_ blocked: Bool) {}
}
#endif
