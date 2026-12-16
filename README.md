# Focus

An iPhone app for getting less distracted. Pick a length up to 2 hours, keep a dialer, Messages, WhatsApp, the browser, a camera, Spotify and Notion one tap away, block every other app while you focus, and make quitting early deliberate. Your data stays on the phone. The only network use is the optional Notion connection, read when Focus is open and now and then in the background.

**Status:** 1.0 in progress. Blocking was tried on an iPhone; the finished app is still being checked ([checklist](docs/device-checks.md)). Not yet on the App Store.

| Today | To-dos | Countdown |
|---|---|---|
| <img src="docs/screenshots/home.png" width="240"> | <img src="docs/screenshots/todos.png" width="240"> | <img src="docs/screenshots/countdown.png" width="240"> |

## What it does

- Sessions of 1, 5, 10, 20, 30 or 60 minutes, or any length up to 2 hours.
- Every app you have not allowed shows "Stay focused" instead of opening. Choose up to 50 allowed apps.
- With blocking off: reminders after about 20 seconds away, at 2 minutes, then every 5 minutes. None after one of the quick buttons, a screen lock or during a call.
- A morning check: from 9am only your essential apps work until you confirm the day's to-dos are written.
- A gratitude check: write one thing you're grateful for each day, checked on the phone for real words and not like the last 5 days. From 12pm only essential apps work until you do. Entries are kept by date on the phone, with a history in Progress. New installs choose both checks at setup; both start off.
- Optionally, connect Notion (one database, or a page of monthly databases). Today's page then drives the app:
  - the morning block lifts once the entry whose Date is today has a to-do, and a plan written the night before means no block;
  - to-dos are grouped, take a priority (P1, P2, P3), and ones ending in "?" are set aside for clarity; struck-through ones count as not needed;
  - Today shows the next one to do, and a session can be for it;
  - at most four reminders a day, each only if still needed.
- A countdown on the Lock Screen and Dynamic Island.
- **Override** to quit early: 10-digit PIN, five easy sums, "are you sure", PIN again. The session is recorded as quit early.
- Journey (a tab with two pages): Calendar, a month at a time, with marks for gratitude, to-dos and focus. Tap a day to see what was written, the day's list and its sessions. Past days' lists are kept as Focus reads Notion, or loaded from Notion when opened.
- To-do reviews (off by default): three times a day, at random between 12pm and 11pm, only essential apps work until you open today's Notion page from Focus, come back, and confirm.
- Stretch: each day one small, slightly uncomfortable thing (say hello to someone new, take a different way). Done, Swap (twice a day) or Not today. It is a nudge and never blocks apps. The level rises as you do them.
- Habit swap: change one small habit for a week, answer Kept it or Missed each day. Everything is kept on the phone.
- Look: each part has its own colour (to-dos green, gratitude rose, stretch orange, habit teal, reviews blue, focus indigo), with light and dark. Settings → Appearance → Lavenderise (off by default) makes everything lavender instead.
- Settings is a tab, not a button on Today.
- Today is laid out by importance: Focus (lengths, custom, Start) always first; then the to-do slot (plan, review, wrap up or next up); then one "Today's practices" card with a line each for gratitude, stretch and habit, which open in a sheet.
- A Done button right after a session (and an optional 5 minute break). Keypads for the PIN, sums and dialer sit at the bottom of the screen.
- Habit: an optional "When I ..." cue, a small celebration when kept, and kind wording after a miss ("never miss twice"). Gratitude shows a line from at least a week ago.
- Weekly look back: from Sunday 6pm to Monday noon, last week's numbers and one intention for the next; kept under Journey > Progress. A nudge, it never blocks.
- Journey's Progress page: a streak of planned days, focus time and to-dos done, week by week.

## Install on your iPhone

Needs a Mac with Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen), `xcbeautify`, an Apple Developer Program membership (blocking needs it) and iOS 26.5 or later.

1. In Xcode, Settings, Accounts, add your Apple ID.
2. On the iPhone, turn on Developer Mode (Settings, Privacy & Security).
3. Put your team ID in `Config/Local.xcconfig` (not committed): `DEVELOPMENT_TEAM = XXXXXXXXXX`
4. Connect the iPhone, unlock it and run `scripts/install_on_phone.sh`.

## TestFlight

`scripts/testflight.sh --upload`; setup and tester notes are in [docs/testflight.md](docs/testflight.md).

## Tests

```bash
scripts/test.sh      # logic tests and a Simulator build
scripts/ui_test.sh   # screen tests in the "iPhone 17" Simulator
```

## Known limits

- Focus cannot stop itself being minimized; it blocks what you try to open next.
- Turning off Screen Time access or deleting Focus ends the blocking.
- Websites are not blocked.
- "Come back" reminders during a session apply only when blocking is off. Do Not Disturb and other Focus modes can hold reminders back.
- Notion is only read, and only while Focus is open or when iOS wakes it in the background. To-do text, priorities, daily counts and each day's to-do list, gratitude entries and focus sessions are kept on the phone.
- Phone is a dialer and Camera a photos-only camera inside Focus; recents, voicemail and video are in Apple's own apps.

## More

[Design](docs/superpowers/specs/2026-11-27-focus-design.md) · [Daily loop](docs/superpowers/specs/2026-12-07-focus-daily-loop-design.md) · [Build plan](docs/superpowers/plans/2026-12-07-focus-daily-loop.md) · [What iOS allows](docs/research/2026-11-27-ios-blocking-feasibility.md)
