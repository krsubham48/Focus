# Morning to-do check: plan

Spec: `docs/superpowers/specs/2026-12-07-focus-morning-todos-design.md`. Test first in each task. No network, no third-party libraries.

1. **Notion quick button.** `QuickApp.notion` after `.spotify`, link `notion://`.
2. **Rules and gate** (`FocusCore/TodoGate.swift`): `TodoState(enabled, confirmedDay)`, `TodoStateStore`, `TodoRules.shouldBlock(now:state:calendar:)` (9:00 to 23:59, 5 s early tolerance), `DayGating(schedule(enabled:), setBlocked(_:))`, `TodoGate(refresh, tick, confirm, setEnabled)`.
3. **Platform:** `FocusShared/SharedTodo.swift` (second shield store from the essentials list), monitor start and end, "Plan your day" shield, app adapter with the repeating schedule.
4. **Screens:** Home card, Settings switch with PIN, essentials wording; UI tests; README and device checks.
