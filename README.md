# Focus

An iPhone app for getting less distracted. Pick a length up to 2 hours, keep a dialer, Messages, WhatsApp, the browser, a camera, Spotify and Notion one tap away, block every other app while you focus, and make quitting early deliberate. Your data stays on the phone. The only network use is the optional Notion connection, read when Focus is open and now and then in the background.

**Status:** 1.0 in progress. Blocking was tried on an iPhone; the finished app is still being checked ([checklist](docs/device-checks.md)). Not yet on the App Store.

| Home | Countdown | Stats |
|---|---|---|
| <img src="docs/screenshots/home.png" width="240"> | <img src="docs/screenshots/countdown.png" width="240"> | <img src="docs/screenshots/stats.png" width="240"> |

## What it does

- Sessions of 1, 5, 10, 20, 30 or 60 minutes, or any length up to 2 hours.
- Every app you have not allowed shows "Stay focused" instead of opening. Choose up to 50 allowed apps.
- With blocking off: reminders after about 20 seconds away, at 2 minutes, then every 5 minutes. None after one of the quick buttons, a screen lock or during a call.
- A morning check: from 9am only your essential apps work until you confirm the day's to-dos are written.
- Optionally, connect Notion (one database, or a page of monthly databases): the morning check then unblocks only if the entry whose Date is today has at least one to-do.
- A countdown on the Lock Screen and Dynamic Island.
- **Override** to quit early: 10-digit PIN, five easy sums, "are you sure", PIN again. The session is recorded as quit early.
- A week-by-week view of completed sessions and focus time.

## Install on your iPhone

Needs a Mac with Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen), `xcbeautify`, an Apple Developer Program membership (blocking needs it) and iOS 26.5 or later.

1. In Xcode, Settings, Accounts, add your Apple ID.
2. On the iPhone, turn on Developer Mode (Settings, Privacy & Security).
3. Put your team ID in `Config/Local.xcconfig` (not committed): `DEVELOPMENT_TEAM = XXXXXXXXXX`
4. Connect the iPhone, unlock it and run `scripts/install_on_phone.sh`.

## Tests

```bash
scripts/test.sh      # logic tests and a Simulator build
scripts/ui_test.sh   # screen tests in the "iPhone 17" Simulator
```

## Known limits

- Focus cannot stop itself being minimized; it blocks what you try to open next.
- Turning off Screen Time access or deleting Focus ends the blocking.
- Websites are not blocked.
- Reminders apply only when blocking is off. Do Not Disturb and other Focus modes can hold them back.
- Phone is a dialer and Camera a photos-only camera inside Focus; recents, voicemail and video are in Apple's own apps.

## More

[Design](docs/superpowers/specs/2026-11-27-focus-design.md) · [Build plan](docs/superpowers/plans/2026-11-27-focus-v1.md) · [What iOS allows](docs/research/2026-11-27-ios-blocking-feasibility.md)
