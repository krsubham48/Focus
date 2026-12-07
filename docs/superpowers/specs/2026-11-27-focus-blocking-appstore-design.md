# Focus 1.0: app blocking and App Store release

**Status: approved 2026-12-01.** Dated 2026-11-27. This changes the [v1 design](2026-11-27-focus-design.md); anything not mentioned here stays as it is there. Items marked **(call)** were not requested and can be changed.

## Why

The first request was to block everything except the essential apps. v1 only reminds, because blocking needs a paid developer account. Focus is now to be published on the App Store, which needs that account anyway, so blocking goes into the first release.

## Goals and limits

**Goals**
- During a session, every app the user has not allowed shows a Focus screen instead of opening.
- Calls, messages, WhatsApp, the browser, camera and music stay usable.
- Blocks always lift when the session ends, even if Focus is closed.
- Pass App Review and publish.

**Not in 1.0**
- Blocking websites. The browser stays fully usable, as first asked. **(call)**
- Booking sessions, accounts, sync, analytics, iPad.
- Stopping someone determined to cheat. Screen Time access can be turned off in Settings, and Focus can be deleted. Focus does not stop app deletion, because Apple's switch for that applies to every app on the phone. **(call)**

**It has failed if**
- an allowed app or a call is blocked,
- apps stay blocked after a session has ended,
- it makes any network request, other than the optional [Notion check](2026-12-07-focus-notion-check-design.md) agreed on 2026-12-07 (the privacy policy must say so).

## Constraints

- Apple Developer Program, paid yearly. Without it, blocking cannot run on a phone and nothing can be published.
- Publishing with blocking needs Apple's **Family Controls (Distribution)** approval for the app and each blocking extension. Reported waits run from a day to more than a month.
- Blocking cannot be tested in the Simulator.
- The app cannot choose or even read the allowed apps. The user picks them in Apple's picker.
- At most **50 allowed apps**. With more, iOS blocks nothing and reports no error (seen on the test iPhone with 54, 2026-12-01). Ticking a category counts every app in it.
- The repository stays public, with no team ID or personal data.

## Approaches

| | | Trade-off |
|---|---|---|
| A | Publish the reminder version, add blocking in an update | Soonest release, nothing blocked at first |
| **B (chosen by the user)** | Blocking in the first release | Matches the request; waits for Apple's approval |
| C | Reminder version only | Least work, weakest |

For blocking itself, Apple's Screen Time frameworks are the only route an App Store app has.

## What changes for the user

### Setup

After the PIN: allow Screen Time access, then pick the apps that stay usable. The screen lists what to tick: Phone, Messages, WhatsApp, Safari (or your browser), Camera, Spotify, and anything else needed, such as maps, payments or sign-in codes. **(call: the suggestions)** Settings can change the list, only when no session is running.

**Two lists (added 2026-12-01, chosen by the user).** iOS does not let an app pre-select apps, so the user picks them once:
- **Essential apps** (Phone, Messages, WhatsApp, Safari, Camera, Spotify): always allowed; changing them takes the PIN.
- **Other apps:** edited freely between sessions.

The 50-app limit covers both together.

If access is refused or later turned off, sessions still work with reminders only, and Home says "Blocking is off". **(call)**

### During a session

- All other apps are blocked from the moment Start is tapped.
- The blocked screen reads "Stay focused" with the time the session ends, and has one button, "Return to Focus". It offers no way to unblock.
- The only way to end early is Override in Focus, unchanged.
- With blocking on, the "come back" reminders stop; the blocked screen is the reminder. "Focus complete" still arrives. With blocking off, reminders work as in v1. **(call)**
- The Shortcuts app guard is removed. **(call)**

### The six buttons

App Review is likely to reject the unofficial links.

| Button | 1.0 |
|---|---|
| Messages, WhatsApp, Spotify | Unchanged |
| Safari | Renamed "Browser"; opens a search page in the default browser **(call)** |
| Phone | Number pad and contact picker inside Focus; iOS places the call. Recents and voicemail are in the Phone app itself **(call)** |
| Camera | Camera inside Focus, photos only, saved to Photos. Video is in the Camera app itself **(call)** |

## How it is built **(call)**

- FamilyControls (permission and picker), ManagedSettings (blocks everything except the chosen apps), DeviceActivity (lifts blocks on time), ManagedSettingsUI (blocked screen).
- Three new extensions: activity monitor, shield look, shield button. They share the session's end time and the allowed list with the app through an App Group.
- Blocks are cleared in three places, each checking the stored end time first: the monitor extension, the app when it opens, and the blocked screen if shown after the end.
- Apple's scheduler needs at least 15 minutes, so shorter sessions register a window that started earlier. This is the riskiest part.
- Minimum iOS rises to 26.5, where the blocked screen can open Focus.
- Rules such as time windows and when to clear stay in `FocusCore`, with tests. Still no network code or third-party libraries.

## App Store release

- A unique store name, since "Focus" is likely taken. The name under the icon stays "Focus". The user picks it.
- Privacy policy and support pages, hosted from the repository. **(call)**
- Description, screenshots, age rating answers, review notes explaining Screen Time use, export compliance answer, updated privacy manifest.
- Free, no purchases, version 1.0.0. **(call)**
- TestFlight on the user's phone before submitting.
- As an individual account, the user's legal name is shown as the seller. Selling in the EU also asks for a trader declaration; the user decides which countries.

## Order of work

1. Install v1 on the iPhone with the free account and run its checks. Needs nothing paid.
2. **User:** enroll in the Apple Developer Program.
3. Request the distribution approval at once, for every bundle ID.
4. Small blocking trial on the iPhone, before building screens around it (checks below).
5. Build, then test on the phone.
6. TestFlight, then submit once approval has arrived.

The button changes and the `FocusCore` rules can be built while enrollment is pending.

## Testing

Unit tests for the new rules; Simulator tests for screens that do not need Screen Time. On the iPhone:

1. The allowed apps appear in the picker, stay usable, and everything else is blocked.
2. Incoming and outgoing calls work, and music keeps playing.
3. 1, 5 and 20 minute sessions unblock on time with Focus closed, and across midnight.
4. Restarting the phone mid-session keeps the block and still lifts it.
5. Override lifts the block at once.
6. "Return to Focus" opens Focus.
7. Whether notifications from blocked apps still arrive. Record the answer.
8. Updating over v1 keeps history.

If allowed apps get blocked anyway (developers report this), try blocking by category list. If that also fails, stop and decide together before going further.

## Steps only the user can do

Enroll and pay, accept Apple's agreements, request the approval (Account Holder only), pick the store name and countries, allow Screen Time and pick apps on the phone, press Submit.

## Left to the builder

Wording, layout of the new screens, type and file names, project settings.
