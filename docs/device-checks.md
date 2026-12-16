# Checks on a real iPhone

Only a real phone can answer these. Result is pass or fail, with a note. No names or device identifiers.

## Focus 1.0

| # | Check | Result | Note |
|---|---|---|---|
| 1 | Updating over the earlier version keeps the PIN and history | pass | Confirmed by the user |
| 2 | The chosen apps stay usable and everything else shows "Stay focused" | pass | Block screen seen; user reported all fine |
| 3 | "Return to Focus" on that screen opens Focus | pass |  |
| 4 | Override lifts the block at once | pass |  |
| 5 | 1, 5 and 20 minute sessions unblock on time with Focus closed, and across midnight | not run | |
| 6 | A restart mid-session keeps the block and still lifts it | not run | |
| 7 | Incoming and outgoing calls work, and music keeps playing | not run | |
| 8 | Notifications from blocked apps: do they arrive? | not run | |
| 9 | The dialer calls a typed number and one picked from Contacts | not run | |
| 10 | A photo taken with Camera appears in Photos | not run | |
| 11 | Messages, WhatsApp, Browser and Spotify open from Focus | not run | |
| 12 | With blocking off, reminders arrive after about 20 s and 2 min; none after locking or during a call | not run | |
| 13 | The countdown shows on the Lock Screen and Dynamic Island | not run | |
| 14 | A 2-hour session ends with the notification and the Done screen | not run | |
| 15 | The app works in Airplane Mode | not run | |

## Blocking trial (iPhone 15)

| Check | Result | Note |
|---|---|---|
| An app that is not allowed is blocked | pass | 5 apps allowed |
| More than 50 allowed apps | fail | 54 chosen: nothing blocked, no error |
| A 2-minute block lifts with Focus closed | pass | Lifted on the second |
| Allowed apps, calls and music during a block | assumed | Not recorded; user chose to continue. Re-check on the finished app |
| A 20-minute block lifts, with a restart in between | assumed | As above |
| Notifications from blocked apps | not run | Re-check on the finished app |

## Morning to-do check

Add Notion to the essential apps first.

| # | Check | Result |
|---|---|---|
| M1 | Before confirming, after 9am: essentials open, other apps show "Plan your day" | not run |
| M2 | "My to-dos are created" lifts the block at once | not run |
| M3 | The next day, with Focus not opened, the block starts at 9am | not run |
| M4 | Restarting the phone keeps the block | not run |
| M5 | A focus session run during the block leaves the block in place afterwards | not run |
| M6 | Confirmed before 9am: nothing is blocked at 9am | not run |

## Notion check

| # | Check | Result |
|---|---|---|
| N1 | Connecting with the real key and database link succeeds | not run |
| N2 | No entry dated today: the card says so and apps stay blocked | not run |
| N3 | Entry without a to-do: the card says so | not run |
| N4 | Entry with a written to-do: apps unblock | not run |
| N5 | In Airplane Mode: "Unblock with PIN" works | not run |

## Daily loop

| # | Check | Result |
|---|---|---|
| D1 | The To-dos tab matches today's page: headings, ticks, struck items as "Not needed", "?" items under Needs clarity | not run |
| D2 | Adding and striking a to-do in Notion shows on coming back to Focus | not run |
| D3 | A ticked to-do shows as done, not as "Not needed" | not run |
| D4 | A priority chosen in Focus stays after reopening | not run |
| D5 | The countdown, blocked screen and Lock Screen show the to-do's name | not run |
| D6 | Tomorrow's to-do written the night before, Focus opened once: no 9am block | not run |
| D7 | The same with Focus left closed for some hours (background read) | not run |
| D8 | Reminders arrive at their times; "Focus 30 min" starts the session | not run |
| D9 | Turning off Screen Time access during a block frees the apps | not run |

## Gratitude

Choose essential apps first. The status screen is Settings > Morning check status.

| # | Check | Result |
|---|---|---|
| G1 | Writing a real line before noon: no block at noon, and the card shows it | not run |
| G2 | Nonsense and a line like one of the last 5 days are refused with a clear message | not run |
| G3 | Nothing written: from 12:00 other apps show "One good thing first" and essentials work | not run |
| G4 | Writing the line in Focus lifts the block at once | not run |
| G5 | "Unblock with PIN" lifts the day without an entry; the history shows no entry for it | not run |
| G6 | With Focus closed, the 12:00 block still starts (status screen shows "timer start") | not run |
| G7 | The 9:30 and 11:30 reminders arrive, and not once the line is written | not run |
| G8 | History in Progress lists entries newest first, with the right dates | not run |
| G9 | Both daily checks due together: the blocked screen shows "Plan your day", and both lift when both are done | not run |
| G10 | First-time setup asks about both checks and both start off | not run |

## Calendar and tabs

| # | Check | Result |
|---|---|---|
| C1 | Five tabs: Today, To-dos, Calendar, Progress, Settings; nothing top right on Today | not run |
| C2 | Calendar marks today with a heart after writing gratitude, and a timer mark after a session | not run |
| C3 | A day opens to its gratitude line, to-dos (ticked, open, not needed) and sessions | not run |
| C4 | After a day passes, its list is still there (kept as Focus read it) | not run |
| C5 | An older day with only a count offers "Load from Notion" and then shows the list | not run |
| C6 | Previous/next month work; the next arrow is off on this month | not run |

## Stretch and habit

| # | Check | Result |
|---|---|---|
| S1 | Today shows one stretch; closing and reopening the app shows the same one | not run |
| S2 | Swap gives a different one, twice, then is greyed out; a done day cannot be swapped | not run |
| S3 | Done with a note shows it on the card, in the Calendar and on the day page | not run |
| S4 | Not today marks the day skipped; a new stretch comes the next day | not run |
| S5 | Reminders at 9:15 (with the text) and 19:00 (only while not done); none with reminders off | not run |
| S6 | Habit: start from the list, answer, see the day number; the 20:00 reminder only while unanswered | not run |
| S7 | After day 7 the card offers New habit and Finish; finished habits count under Progress | not run |
| S8 | Settings → Daily stretch off removes the card and the stretch reminders | not run |

## To-do reviews

| # | Check | Result |
|---|---|---|
| R1 | Turn on in Settings; the status screen shows 8 review timers in iOS (today's remaining plus two days) | not run |
| R2 | At a review moment a notification arrives and other apps show "Review your to-dos" while Focus stays open | not run |
| R3 | Today shows the card; Open today's page opens Notion; coming back shows the confirm button; confirming lifts the block | not run |
| R4 | The confirm button does not appear if Focus was not left (cancel the open prompt) | not run |
| R5 | With Focus closed the whole time, the block still starts at the moment | not run |
| R6 | Unblock with PIN lifts it; turning the reviews off takes the PIN | not run |
| R7 | Calendar and day page show reviews done, missed and let through | not run |
| R8 | After days without opening Focus, new moments appear once it is opened (status screen timer count) | not run |

## Look

| # | Check | Result |
|---|---|---|
| L1 | Default look: each card has its own colour; text readable in light and dark mode | not run |
| L2 | Settings → Lavenderise on turns everything lavender and keeps you on Settings; off brings the colours back | not run |
| L3 | A blocked app's screen and the Live Activity follow the choice (may need a new block or session to refresh) | not run |

## Layout and weekly look back

| # | Check | Result |
|---|---|---|
| D1 | Today: Focus card first, then the to-do slot, then Today's practices; each practice row opens a sheet with Done | not run |
| D2 | After a session, Done returns at once; Take a 5 minute break starts and ends one | not run |
| D3 | PIN, sums and dialer keypads sit at the bottom and are reachable with one thumb | not run |
| D4 | Journey tab: picker switches Calendar and Progress | not run |
| D5 | Sunday after 6pm (or Monday before noon) the Fresh start card appears; saving it hides the card and lists the intention under Progress | not run |
| D6 | Sunday 6pm notification "Look back at your week" arrives; turning the weekly look back off in Settings removes it | not run |
| D7 | Habit cue shows as "When I ..."; keeping it shows "Nice. That counts."; after a missed day "Never miss twice." | not run |
