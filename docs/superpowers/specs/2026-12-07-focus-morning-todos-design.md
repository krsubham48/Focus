# Morning to-do check

**Status: approved 2026-12-07.** Adds to the [1.0 design](2026-11-27-focus-blocking-appstore-design.md). Items marked **(call)** were not requested.

## Why

The day should start with writing to-dos, before other apps get any attention.

## Behaviour

- Every day, weekends included **(call)**, from 9am only the essential apps work until the user taps **My to-dos are created**.
- Confirming earlier means nothing is blocked that day.
- The block lifts at 11:59pm, so nothing is blocked overnight. **(call)**
- "Other apps" are blocked too until confirmed. Calls always work.
- Focus sessions work as usual.
- Home shows a card until confirmed, with the button and a Notion button.
- The blocked screen reads "Plan your day".
- A Settings switch turns the check off; that takes the PIN. On by default, time fixed at 9am. **(call)**
- Notion joins the essentials wording and the quick buttons. The user ticks it in Apple's picker.
- Needs blocking set up. Without it there is no card and nothing is blocked.

## Approaches

| | Trade-off |
|---|---|
| **A daily Screen Time schedule (chosen)** | Starts with Focus closed; timing must be checked on the phone |
| Block only when Focus is opened | Dodged by not opening it |
| A reminder at 9am | Blocks nothing |

## How

The monitor extension runs a repeating 9am to 11:59pm schedule and applies a second shield, separate from the session's, so neither clears the other. The app re-checks whenever it opens. Rules live in `FocusCore`; the on/off switch and the confirmed day are kept in the App Group.

## Not included

Checking that to-dos really exist in Notion. A button is enough for now.

## To check on the iPhone

Blocking starts at 9am with Focus closed; it survives a restart; confirming lifts it at once; the next day it comes back; a session ending during the block leaves the block in place.
