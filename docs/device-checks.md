# Checks on a real iPhone

Only a real phone can answer these. Result is pass or fail, with a note. No names or device identifiers.

| # | Check | Result | Note |
|---|---|---|---|
| 1 | Messages, WhatsApp, Browser and Spotify open and the back link returns to Focus; the Phone dialer places a call; a photo taken with Camera appears in Photos | not run | |
| 2 | Start 10 minutes, swipe Home: a reminder arrives after about 20 s and again at 2 min | not run | |
| 3 | Start 10 minutes, lock the phone for 3 minutes: no reminder | not run | |
| 4 | Make and receive a phone call and a WhatsApp call during a session: no reminder | not run | |
| 5 | The countdown shows on the Lock Screen and Dynamic Island | not run | |
| 6 | With the guard set up, opening a guarded app brings Focus forward without asking | not run | |
| 7 | After restarting the phone, check 6 still works | not run | |

## Before calling it stable

| Check | Result | Note |
|---|---|---|
| A 2-hour session ends with the notification and the Done screen | not run | |
| Calls during a session are unaffected | not run | |
| Reinstalling with the script keeps history | not run | |
| The app works in Airplane Mode | not run | |

## Blocking trial (iPhone 15)

| Check | Result | Note |
|---|---|---|
| An app that is not allowed is blocked | pass | 5 apps allowed |
| More than 50 allowed apps | fail | 54 chosen: nothing blocked, no error |
| A 2-minute block lifts with Focus closed | pass | Lifted on the second |
| Allowed apps, calls and music during a block | assumed | Not recorded; user chose to continue. Re-check on the finished app |
| A 20-minute block lifts, with a restart in between | assumed | As above |
| Notifications from blocked apps | not run | Re-check on the finished app |
