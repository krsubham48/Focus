import FamilyControls

/// What the setup screens need. The Simulator cannot do Screen Time, so tests use a stand-in.
@MainActor protocol BlockingSetup: AnyObject {
    var hasAccess: Bool { get }
    var isReady: Bool { get }
    var selection: FamilyActivitySelection { get }
    func refresh()
    func requestAccess() async -> Bool
    func save(_ selection: FamilyActivitySelection)
}

#if DEBUG
/// Screen Time cannot work in the Simulator. Stands for a phone where access is not given.
final class NoAccessSetup: BlockingSetup {
    let hasAccess = false
    let isReady = false
    let selection = FamilyActivitySelection(includeEntireCategory: true)
    func refresh() {}
    func requestAccess() async -> Bool { false }
    func save(_ selection: FamilyActivitySelection) {}
}
#endif
