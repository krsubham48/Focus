# Stretch and habit swap: small changes that break comfort zones

**Status: approved 2026-12-16 ("lets try your approach").** Items marked **(call)** were not requested. Builds on the [gratitude check](2026-12-15-focus-gratitude-design.md).

## Why

The user is building Focus for personal use, aiming at an app that pushes for positivity and breaks comfort zones by altering small but distinctive habits. Success: most days include one small uncomfortable thing done on purpose, and one habit is being changed for a week at a time, with a record to look back on.

## Release plan

Every change goes through to external testing in TestFlight. Only the final App Store release waits.

## The daily stretch

- Each day Focus picks one **stretch**: a small, slightly uncomfortable thing that can be done that day ("Take a different way to somewhere you go often", "Call someone you haven't spoken to in a month").
- A card on Today shows it with its kind (Social, Explore, Body, Kindness, Mind) and three buttons: **Done**, **Swap**, **Not today**.
- **Done** asks for an optional line on how it felt. The day is saved in the calendar.
- **Swap** gives another one. At most **2 swaps a day**, so the hard one can't be dodged forever. **(call)** A done or skipped day cannot be swapped.
- **Not today** is kept as a skipped day and ends that day's streak.
- It is a nudge, never a block. **(call)**

### How a stretch is chosen

- About 50 stretches ship with the app, in three levels of difficulty and five kinds.
- The level rises as stretches are done: level 1 at the start, level 2 after 7 done, level 3 after 14. **(call)**
- The pick is the same all day, whatever the number of opens, and differs from day to day. A stretch seen in the last 30 days is not chosen again unless nothing else is left, and the kind differs from yesterday's where possible.
- Positivity is built in: the Kindness kind is about others (a thank-you, a compliment, a small unasked help).

## The habit swap

- One habit is changed at a time, for **7 days**. **(call)** Chosen from a short list ("No phone for the first 30 minutes", "Stairs instead of the lift", "Water before coffee") or written by the user.
- A card on Today: **Kept it** or **Missed**, once a day, changeable until the day ends.
- The card shows the day number (day 3 of 7) and the run of days kept.
- After day 7: "Week done. Keep going, pick a new one, or finish." Nothing ends by itself. Finished swaps are kept as history.

## Where it shows

- **Today:** the stretch card, and the habit card once one is chosen. A stretch and gratitude are separate cards.
- **Calendar:** a mark for a done stretch and a mark for a kept habit day. A day opens to the stretch, the note, and the habit.
- **Progress:** the streak of done stretches, and how many are done in all.
- **Settings:** a switch for the stretch, and for its reminders. Stretches default **on**, since they never block. **(call)**

## Reminders

- 9:15 "Today's stretch" with the text. 19:00 "There's still time for today's stretch", only while it is not done or skipped. **(call)**
- The habit has one at 20:00 "Did you keep it today?" while the day is unanswered. **(call)**
- Reminders follow the daily reminders switch.

## Data and privacy

- Kept on the phone only, with the day's date: the stretch, its status and note, the habit and which days it was kept. Nothing leaves the phone. The privacy text must say so.

## Limits

- The stretches are written by the app, not generated or personalised beyond level and kind.
- Whether the user really did it is taken on trust.

## Order of work

1. The library and the picker, with tests.
2. Stretch state and gate; habit state and gate, with tests.
3. The cards, calendar marks, Progress and Settings.
4. Reminders; docs; build, install, TestFlight upload.

## Not included

A weekly review, user-written stretches, sharing, points or badges, blocking apps for either.

## Left to the builder

Wording of stretches and messages, the exact list of habit suggestions, file and type names.
