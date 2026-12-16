# Random to-do reviews

**Status: requested 2026-12-16; built; calls marked (call).** Builds on the [9am check](2026-12-15-focus-gratitude-design.md) mechanics (a ManagedSettings store, DeviceActivity timers, an extension that applies the block while Focus is closed).

## What was asked

Three times a day, at random moments between 12pm and 11pm (changed from 9am by the user), a review of the day's to-do list is compulsory. At each one Focus sends a notification and shows a button to open the day's Notion page. Until that page has been opened from that button, only essential apps work. Once it has, a second button acknowledges the review and everything unlocks.

## Behaviour

- **Times.** Each day gets 3 review moments, chosen at random, one in each of three windows: 12:00–14:30, 15:30–18:30, 19:30–22:30. **(call)** The windows keep reviews at least an hour apart and the last well before midnight.
- **Planned ahead.** Times for today and the next two days are chosen and saved, so the block can start while Focus is closed. They are chosen once and never change. **(call)**
- **At the moment:** a notification "Time to review your to-dos", and from then on only essential apps work.
- **On Focus's Today screen** while a review is due: a card "Review today's to-dos" with **Open today's page**. Tapping opens the day's Notion page (the same page the To-dos tab reads).
- **After the page was opened and the user returns to Focus,** the card shows **I've reviewed my to-dos**. Tapping lifts the block. **(call)** The acknowledge button appears only after returning from Notion, so it takes a real visit; Focus cannot tell what was looked at.
- **Without a page.** If Notion is not connected, or today has no page yet, there is nothing to open: the card says so and offers the acknowledge button at once. **(call)** Otherwise the block could never lift.
- **PIN.** "Unblock with PIN" lifts it, as for the other blocks.
- **Several due.** If a second review starts before the first was acknowledged, there is still one block; one acknowledgement clears every review that has started. **(call)**
- **The end of the day** clears it: unacknowledged reviews are marked missed and shown so on the day's page.
- **Switch.** Settings → "Random to-do reviews", off by default. **(call)** Turning it off takes the PIN. New installs choose it at first-time setup with the other two daily checks.
- **Reminders.** Follow the daily reminders switch only for the notification itself; the block does not depend on notifications being allowed.

## Where it shows

- **Today:** the review card, above the stretch.
- **Calendar and day page:** reviews done and missed that day. **(call)**
- **Progress:** reviews acknowledged this week. **(call)**
- **Morning check status:** the review lines in the log, so a block that did not apply can be explained.

## How it works

- Own ManagedSettings store `focus.review`, so it does not interfere with the session, 9am or noon blocks.
- One non-repeating DeviceActivity timer per review moment, from the moment to 23:59 of that day. At most 9 at a time, with the three other existing ones well under the system's limit. Registered whenever Focus opens or refreshes in the background; the extension applies the block at the start and clears it at the end.
- Saved state shared with the extension in the app group: the chosen moments, whether the page was opened, and what was acknowledged.
- If Focus is not opened for more than 2 days, no new moments are scheduled until it is. **(call)** The background refresh extends them when iOS allows it.

## Limits

- Opening a page cannot be verified beyond the tap and the return.
- A phone restart or a force-quit app is handled by the timers; a day with no opening of Focus for 3 days will have no reviews.

## Not included

User-chosen times or counts, a streak of reviews, blocking by Notion contents.

## Order of work

1. Rules and state: choosing times, due and acknowledged, with tests.
2. The gate, shared block and timers.
3. The card, Settings, setup choice, calendar and Progress.
4. Notification times; docs; build, install, TestFlight.
