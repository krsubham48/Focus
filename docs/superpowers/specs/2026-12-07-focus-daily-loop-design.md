# The daily loop: Today, To-dos, Progress

**Status: approved 2026-12-07.** Adds to the [morning check](2026-12-07-focus-morning-todos-design.md) and [Notion check](2026-12-07-focus-notion-check-design.md). Screens were mocked on a private design canvas. Items marked **(call)** were not requested.

## Why

Planning, focusing and tracking are separate pieces today. The user wants to-dos listed, grouped, prioritised and reminded, to finish them faster. Success: opening Focus at any hour shows the one thing to do next.

## Approaches

| | | Trade-off |
|---|---|---|
| **A (recommended)** | Today screen follows the day: plan, sort, focus, wrap up | Home and tabs change |
| B | Add a To-dos tab, leave the rest | Less work; the pieces stay unconnected |
| C | One long screen with everything | Fewer taps; crowded |

## Navigation **(call)**

Three tabs: Today, To-dos, Progress (was Stats). Settings opens from a button on Today. One filled button per screen.

## Today

| When | Shows | Main button |
|---|---|---|
| After 9am, no to-do yet | "Plan your day", time last checked, Check again | Open today in Notion |
| Planned | Planned time, focus time, to-dos done; Next up; lengths | Start |
| Evening (from 8pm **(call)**), or all done | Done and focus totals, still open | Open tomorrow in Notion |

- Start is always on the screen: pale under the morning and evening cards. (Added while planning; the evening mock-up left it out.)
- **Next up** is the open to-do with the highest priority, then page order. Change lists the open to-dos and "No task". The two after it are named under Start.
- Lengths stay 1, 5, 10, 20, 30, 60 and custom. A to-do's estimate preselects one.
- Without Notion connected there is no Next up, and the morning card keeps its confirm button.

## Morning check

- With Notion connected, Focus checks each time it opens. The card stays until today's page has at least one to-do with text that is not struck through, then apps unblock without a tap.
- A confirmation tapped before Notion was connected no longer counts.
- If Notion can't be reached, the PIN unblocks, as now.
- **Plan tonight (call):** every check also looks at tomorrow's page. If it has a to-do, tomorrow is not blocked. Confirmed days become a list, not one day.

## The list changes through the day

Added 2026-12-07 from the user: items are added and struck through, never deleted; a "?" at the end means the item needs more clarity.

- Focus reads again every time you come back to it.
- **Struck through** and not ticked means not needed any more (a ticked item is done): shown dimmed as "Not needed", and left out of counts, reminders, Next up and the morning check. A partly struck item still counts. **(call)**
- **Ending in "?"**: listed first under "Needs clarity", with a link to add detail in Notion. Still open. Next up takes clear to-dos first. **(call)** Removing the "?" puts it back in its group.
- A new to-do has no priority yet, so it counts as "to sort".

## To-dos tab (view only)

- Reads today's page. Done items show struck through. Nothing is written to Notion.
- Groups: the page's own headings; without them, Work, Calls and messages, Money, Health, Learning, Errands, Other, chosen on the phone by keywords. **(call)**
- **Priority can be set and changed at any time:** tap the chip and choose P1, P2, P3 or none. The same chip is on Next up and on the evening's still-open list.
- A to-do typed as "P1 ..." in Notion starts with it; a priority changed in Notion later wins over one chosen in Focus. **(call)** Kept on the phone, by Notion block ID.
- Filters All, Open, P1. "Focus on these" starts a session for a group. Refresh, and open today's page.
- **Sort priorities:** one to-do at a time, an optional estimate (10, 20, 30 minutes, 1 hour) and P1, P2 or P3. Offered when a new plan has unsorted to-dos. A note, not a block, past three P1s. With nothing left unsorted, it can run again over all open ones. **(call)**
- The last list is kept on the phone and shown offline with the time it was read.

## Sessions with a to-do

The to-do's name (or the group's) shows on the countdown, the blocked screen, the Lock Screen and the Done screen. Done still has no buttons. Sessions without a to-do work as now.

## Reminders **(call: times and conditions)**

| Time | Sent only if | Says |
|---|---|---|
| 9:00 | No plan yet | Plan your day |
| 11:00 | Nothing done and no session today | Start with the top to-do; action "Focus 30 min" |
| 16:00 | P1 or P2 still open | Names them |
| 21:00 | Tomorrow has no to-do | Plan tomorrow |

None during a session. A switch and the times are in Settings.

## Background reading

Added 2026-12-07, agreed by the user.

- Now and then iOS lets Focus read Notion while closed, so reminders, planned days and the morning block follow the latest list. iOS decides when; nothing depends on it happening.
- For that, the Notion key becomes readable after the phone's first unlock, even with the screen locked. The PIN's protection is unchanged.

## Progress

Streak of planned days, the existing weekly focus chart, to-dos done, sessions quit early, and a line per day. To-do counts are those seen when Focus last read that day; yesterday is read once more.

## Look

Keep the solid lavender. Darker secondary text in light mode, which is hard to read now. Quick buttons in rows of four. Red text on the allowed-apps buttons stays, as the user asked.

## Limits

- Notion is read while Focus is open and, in the background, only when iOS allows, so a reminder can mention something already ticked or struck, and miss something just added.
- A to-do written before 9am unblocks only once Focus has seen it.
- Priorities do not appear in Notion.

## Privacy

To-do text, priorities and daily counts stay on the phone. The session's to-do name is shared with the blocked screen and Lock Screen. The only network use is still Notion. The privacy policy must say this.

## Order of work

1. Navigation, morning auto-check, To-dos tab, Next up, sessions with a to-do.
2. Sort priorities, reminders, plan tonight.
3. Progress, evening view, look.

## Not included

Ticking inside Focus, the habit checkboxes, widgets, Siri.

## Left to the builder

Wording, file and type names, keyword lists, how Notion lookups are cached.
