import FamilyControls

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
/// Screen Time cannot work in the Simulator. Stands for access not given, or for essentials already chosen.
final class StandInSetup: BlockingSetup {
    let hasAccess: Bool
    let essentialsLocked: Bool
    let isReady = false
    let essentials = FamilyActivitySelection(includeEntireCategory: true)
    let others = FamilyActivitySelection(includeEntireCategory: true)

    init(locked: Bool) {
        hasAccess = locked
        essentialsLocked = locked
    }

    func refresh() {}
    func requestAccess() async -> Bool { false }
    func save(essentials: FamilyActivitySelection, others: FamilyActivitySelection) {}
}
#endif
