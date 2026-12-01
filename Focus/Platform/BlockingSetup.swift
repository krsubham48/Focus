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
