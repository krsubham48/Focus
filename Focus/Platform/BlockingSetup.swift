import FamilyControls
import FocusCore

/// What the setup screens need. The Simulator cannot do Screen Time, so tests use a stand-in.
@MainActor protocol BlockingSetup: AnyObject {
    var hasAccess: Bool { get }
    var isReady: Bool { get }
    var essentials: FamilyActivitySelection { get }
    var others: FamilyActivitySelection { get }
    var essentialsLocked: Bool { get }
    var essentialCount: Int { get }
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
    var essentialCount: Int { essentialsLocked ? 1 : 0 }
    let essentials = FamilyActivitySelection(includeEntireCategory: true)
    let others = FamilyActivitySelection(includeEntireCategory: true)

    init(_ mode: String?) {
        hasAccess = mode != nil
        // "noEssentials": blocking is set up, but only from before essentials were a separate list.
        essentialsLocked = mode != nil && mode != "noEssentials"
        isReady = mode == "on" || mode == "noEssentials"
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
