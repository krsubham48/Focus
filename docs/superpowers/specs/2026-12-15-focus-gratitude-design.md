# Gratitude: one thing a day

**Status: approved 2026-12-15 ("go"); built the same day.** Items marked **(call)** were not requested. Builds on the [morning check](2026-12-07-focus-morning-todos-design.md).

## Why

The user wants Focus to move towards a positivity app. A daily line of gratitude is the first step. Success: most days start with a real, new line written by the user, and nobody is stuck behind a block for something Focus misjudged.

## Approaches

| | | Trade-off |
|---|---|---|
| **A (recommended)** | Rules on the phone check the text; a second, independent block at noon | No network, works on every supported iPhone; some wrong rejections, so a PIN way out |
| B | Apple's on-device language model judges the text | Smarter, but only on newer iPhones with Apple Intelligence; the test phone has none |
| C | Only a minimum length | Simple; accepts "asdf asdf asdf" |

## The day

- Today shows a card: "One thing you're grateful for today". A text box, a **Save** button, and what is wrong in plain words when the text is refused.
- Saved: the card becomes a quiet line with what was written, and the block never starts that day.
- From **12:00**, with nothing saved for the date, only the essential apps work. It lifts on saving, or at 23:59 **(call, same as the morning check)**.
- Entries are kept by calendar date, one per date. A saved entry can be edited the same day; the new text must pass the same checks. **(call)**

## What counts as a good entry

Checked on the phone, in this order. The first failure is the message shown.

1. **Length:** at least 3 words and 12 letters, at most 280 characters. "Write a little more: a few words about what you're grateful for."
2. **Not mashing:** no run of 4 or more of the same letter; no word with more than 5 consonants in a row; not all one repeated word. "That doesn't look like words. Try a sentence."
3. **Real words:** the language is detected (Apple's language detection). Where the iPhone's spell-checker has that language, at least 60% of the words must be known to it; names and places that are capitalised do not count against. Where it has none, only rules 1, 2 and 4 apply. **(call)**
4. **Something grateful, not nothing:** refused if it is only numbers, links, or a web address.
5. **New:** compared with the entries of the last 5 calendar days (not 5 entries; days with nothing are skipped):
   - the same after lower-casing, removing punctuation and extra spaces, or
   - sharing most words: of the shorter text's meaningful words (without "the", "a", "I", "for" and similar), 70% or more also in one earlier entry.
   "You wrote something very similar on Tuesday. What is a different thing?" The tuning is a **call**.

The rules can be wrong. The refusal message never calls the user a liar, and the PIN way out is always one tap away.

## The way out

"Unblock with PIN" on the blocked screen's card in Focus, as the morning check has. It lifts that day's block but writes nothing. **(call: same as the morning check)** It does not count as a day of gratitude in the history.

## Settings

- A switch "Gratitude check at 12pm". Turning it off takes the PIN.
- **Off by default for a new install; chosen at setup. (call)** Existing installs keep what they have: the morning check stays on, gratitude stays off until chosen. The setup question covers the 9am check as well, which settles the open tester question.
- Reminders **(call)**: 9:30 "One line of gratitude?" and 11:30 "Noon is close: one line keeps your apps open." Sent only while the day is empty, with the daily reminders switch in Settings.
- It needs blocking on and essential apps chosen, as the morning check does. Without them, Today shows the same banner and no card claims a block.

## History

- A **Gratitude** section in Progress: the streak of days written, and every entry newest first with its date. Tapping one shows it whole. Nothing is edited from the list except today's.
- Plain text only, kept on the phone.

## How it blocks

- A separate Screen Time block named "gratitude", with its own daily timer from 12:00 to 23:59, so it and the morning check never clear each other.
- Both blocks use the essentials list. If either block is due, the blocked screen says so: "Write one thing you're grateful for in Focus." or "Plan your day".
- The timer, the app opening, and the blocked screen all re-check the saved state, as the morning check does.
- The status screen in Settings gains the gratitude block: state, timer, and its diary lines. Failures are written down, never silent.

## Data

- `gratitude.json` in the shared folder: the switch and entries `{date: text, savedAt}`, so the timer extension can tell whether today is written. The text stays on the phone; the shared folder is the app's own group.
- Dates are kept as `YYYY-MM-DD` in the phone's calendar and time zone at the moment of writing.
- History is kept without a limit.

## Privacy

Entries never leave the phone and are not sent anywhere. The privacy policy and the App Store privacy answers must say so. The only network use is still the optional Notion connection.

## Limits

- Judging text with rules is imperfect. Some unusual but real entries will be refused, and some careful nonsense will pass.
- Another language than the iPhone knows gets only the structural checks.
- A phone that changes time zone mid-day can see a different date; the entry belongs to the date it was written on.

## Order of work

1. The checks (length, mashing, words, new) as plain logic with tests, and the entry store.
2. The card on Today, saving, and history in Progress.
3. The noon block, its timer, the blocked screen, the status screen, and the PIN way out.
4. Setup question (both checks), reminders, privacy text, TestFlight build.

## Not included

Photos, mood tracking, sharing, a cloud backup, prompts or quotes, a number of things per day.

## Left to the builder

Wording of messages, the stop-word list, the exact thresholds above if tests show they refuse real sentences, file and type names.
