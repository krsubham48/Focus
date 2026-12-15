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
    /// The apps that always stay usable. Changing them takes the PIN.
    private(set) var essentials: FamilyActivitySelection
    /// The rest of the allowed apps.
    private(set) var others: FamilyActivitySelection
    private(set) var hasAccess: Bool

    @ObservationIgnored private let store = ManagedSettingsStore(named: .init(AppGroup.storeName))
    @ObservationIgnored private let center = DeviceActivityCenter()
    @ObservationIgnored private let activity = DeviceActivityName(AppGroup.activityName)

    init() {
        essentials = Self.saved(AppGroup.essentialsURL)
        others = Self.saved(AppGroup.selectionURL)
        hasAccess = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    var isReady: Bool {
        hasAccess
            && BlockingRules.allowedProblem(essential: essentials.applicationTokens, others: others.applicationTokens)
                == nil
    }

    var essentialsLocked: Bool { !essentials.applicationTokens.isEmpty }
    var essentialCount: Int { essentials.applicationTokens.count }

    /// Access can be turned off in Settings while the app is away.
    func refresh() {
        hasAccess = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func requestAccess() async -> Bool {
        try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        refresh()
        return hasAccess
    }

    func save(essentials: FamilyActivitySelection, others: FamilyActivitySelection) {
        self.essentials = essentials
        self.others = others
        Self.write(essentials, to: AppGroup.essentialsURL)
        Self.write(others, to: AppGroup.selectionURL)
    }

    func block(now: Date, until end: Date, task: String?) -> Bool {
        refresh()
        // Not cleared here: just after launch iOS can report access late, over a block that still holds.
        guard isReady, let url = AppGroup.stateURL else { return false }
        do {
            // The end is saved first: stopping the old timer makes the monitor read it.
            try BlockStateStore(url: url).save(sessionEnd: end, task: task)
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
        store.shield.applicationCategories = .all(except: essentials.applicationTokens.union(others.applicationTokens))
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

    private static func saved(_ url: URL?) -> FamilyActivitySelection {
        url.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: $0) }
            ?? FamilyActivitySelection(includeEntireCategory: true)
    }

    private static func write(_ selection: FamilyActivitySelection, to url: URL?) {
        guard let url else { return }
        try? PropertyListEncoder().encode(selection).write(to: url, options: .atomic)
    }
}
