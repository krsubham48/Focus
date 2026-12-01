import DeviceActivity
import FamilyControls
import FocusCore
import Foundation
import ManagedSettings
import Observation

/// Blocks every app except the chosen ones, using Apple's Screen Time frameworks.
@MainActor
@Observable
final class ScreenTimeBlocker: Blocking, BlockingSetup {
    private(set) var selection: FamilyActivitySelection
    private(set) var hasAccess: Bool

    @ObservationIgnored private let store = ManagedSettingsStore(named: .init(AppGroup.storeName))
    @ObservationIgnored private let center = DeviceActivityCenter()
    @ObservationIgnored private let activity = DeviceActivityName(AppGroup.activityName)

    init() {
        selection = Self.savedSelection() ?? FamilyActivitySelection(includeEntireCategory: true)
        hasAccess = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    var isReady: Bool {
        hasAccess && BlockingRules.selectionProblem(appCount: selection.applicationTokens.count) == nil
    }

    /// Access can be turned off in Settings while the app is away.
    func refresh() {
        hasAccess = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func requestAccess() async -> Bool {
        try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        refresh()
        return hasAccess
    }

    func save(_ selection: FamilyActivitySelection) {
        self.selection = selection
        guard let url = AppGroup.selectionURL else { return }
        try? PropertyListEncoder().encode(selection).write(to: url, options: .atomic)
    }

    func block(now: Date, until end: Date) -> Bool {
        refresh()
        // Not cleared here: just after launch iOS can report access late, over a block that still holds.
        guard isReady, let url = AppGroup.stateURL else { return false }
        do {
            // The end is saved first: stopping the old timer makes the monitor read it.
            try BlockStateStore(url: url).save(sessionEnd: end)
            center.stopMonitoring([activity])
            let window = BlockingRules.window(now: now, end: end)
            try center.startMonitoring(
                activity,
                during: DeviceActivitySchedule(
                    intervalStart: BlockingRules.components(window.start, calendar: .current),
                    intervalEnd: BlockingRules.components(window.end, calendar: .current),
                    repeats: false))
        } catch {
            // Without the timer nothing would lift the block while Focus is closed.
            unblock()
            return false
        }
        store.shield.applicationCategories = .all(except: selection.applicationTokens)
        // iOS can refuse a list without saying so.
        guard store.shield.applicationCategories != nil else {
            unblock()
            return false
        }
        return true
    }

    func unblock() {
        store.clearAllSettings()
        if let url = AppGroup.stateURL { try? BlockStateStore(url: url).save(sessionEnd: nil) }
        center.stopMonitoring([activity])
    }

    private static func savedSelection() -> FamilyActivitySelection? {
        guard let url = AppGroup.selectionURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
    }
}
