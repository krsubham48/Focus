# TestFlight

## Once: create the app in App Store Connect

1. Open [App Store Connect](https://appstoreconnect.apple.com), **Apps**, **+**, **New App**.
2. Platform **iOS**. Name: unique and at most 30 characters ("Focus" alone is taken). It can change before the App Store release. The name under the icon stays "Focus".
3. Primary language English, Bundle ID `io.github.krsubham48.focus`, SKU `focus-ios`.

## Each new version to test

```bash
scripts/testflight.sh --upload
```

Apple takes some minutes to process a build. A build can be tested for 90 days.

## Your own phones (internal testing, no review)

**TestFlight** tab, **Internal Testing**, **+**: make a group and add yourself. Install Apple's TestFlight app on each phone signed in with your Apple ID.

## Other people (external testing)

**TestFlight** tab, **External Testing**, **+**: make a group, add the build, fill in the test information below, submit for Beta App Review, then turn on the **Public Link** and send it. The first build of a version is reviewed; later ones may not be.

### Beta app description

> Focus helps you plan your day and stick to it. Start a timed session and every app except the ones you choose stays blocked until it ends. An optional morning check keeps only essential apps usable until your to-dos are written; connect your own Notion to see, prioritise and be reminded about them. Your data stays on your phone.

### Review notes

> Focus uses Screen Time with individual authorization, to block apps on the user's own device. To try it: finish setup, allow Screen Time access, choose a few essential apps, start a 1 minute session and open any other app. "Override" in Focus ends a session early (it asks for the PIN chosen at setup). The Notion connection is optional and needs the user's own Notion; nothing else depends on it.

### What to test

- Setup: PIN, Screen Time access, choosing essential apps.
- A 5 minute session: other apps blocked, essentials and calls work, apps free again afterwards.
- Ending early with Override.
- The 9am to-do check, and reminders.
- The gratitude check: write a real line, try nonsense and a repeat of an earlier day, and see that apps are blocked from 12pm until it is written.
- Appearance: the default colours, and Settings → Lavenderise on and off, in light and dark mode.
- Random to-do reviews (turn on in Settings): at each one, apps are blocked until you open the page from Focus, come back and tap the confirm button; the PIN also lifts it.
- The daily stretch on Today: Done with a note, Swap, Not today; and the habit card for a week of a changed habit. Both show in the Calendar.
- With your own Notion: the To-dos tab, priorities, Next up.

## For testers

- Needs an iPhone with **iOS 26.5 or later**. Install **TestFlight** from the App Store, then open the link you were sent.
- At setup, choose a 10-digit PIN and note it. Allow Screen Time access, and tick **single apps** (not categories) that must always work, at most 50: phone, messages, maps, payments, sign-in codes.
- At setup you choose two daily checks; both start off. The 9am check keeps only those apps working until your to-dos are written. The gratitude check does the same from 12pm until you write one thing you're grateful for. Turn either off in Settings (it asks for your PIN).
- Stuck behind a block? Use **Override** in Focus, or turn off Screen Time access for Focus in the iPhone's Settings, or delete the app.
- Feedback: take a screenshot and choose to share it as beta feedback, or use **Send Beta Feedback** in TestFlight.
