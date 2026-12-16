# Declutter, and what research suggests adding

**Status: built 2026-12-16 (Today layout, Journey tab, Done button, bottom keypads, habit cue/celebration/never-miss-twice, gratitude look-back, weekly look back). Calls marked (call).**

## Why

Today had grown into a stack of cards: focus, to-dos, gratitude, stretch, habit, review, banners. The app's essence is the focus timer; the to-do compulsion is second. Everything else must support them without crowding them. The user also named: a Done button on the finished screen (no waiting), and keypads at the bottom of the screen where a thumb reaches.

## Layout

**Tabs: 4, not 5.** Today · To-dos · Journey · Settings. (call) Journey holds the Calendar and Progress behind one picker, since both look back.

**Today, top to bottom**
1. **Focus** (always first): lengths (presets and custom) and Start. Large, one card.
2. **To-do compulsion** (second): the plan-your-day card when due, the review card when due, otherwise Next up and the tiles. Whatever is blocking apps rises to the top of this slot.
3. **Today's practices**: one card with a row each for Gratitude, Stretch and Habit. A row is one line: icon, name, status (done tick, "Due by noon", "Day 3 of 7"). Tapping a row opens its full card in a sheet. (call) Rows that are switched off do not appear; with all off, the card is gone.
4. **Banners** (blocking off, essentials missing) shrink to one thin status line only when something needs fixing.

**Finished session:** a **Done** button at once (and a **Take a 5 minute break** button beside it). (call) The automatic return stays as a fallback, after 30 seconds, so there is time to choose.

**Keypads:** wherever a number pad is shown (PIN, change PIN, override sums, dialer), the title and dots sit at the top and the pad is pinned to the bottom of the screen, above the home indicator.

**Settings:** grouped under Daily checks, Habits and practices, Blocking, Appearance, PIN, Notion, About. (call) Same switches, fewer headers.

## What the research says, and what it adds

Each item says how strong the evidence is. Weak evidence is used only for wording, never as a rule.

| Source | Finding | Added to Focus |
|---|---|---|
| Gollwitzer & Sheeran 2006 meta-analysis (94 tests, 8,000+ people) | "If X, then I will Y" plans raise goal attainment (d = 0.65 over goals alone); smaller in health-behaviour reviews (g ≈ 0.3) | An optional **cue** when starting a habit: "When ___, I will ___". Shown on the habit card. |
| BJ Fogg, Tiny Habits (popular, widely cited, little peer-reviewed testing) | Anchor to an existing routine, keep it tiny, celebrate straight away | The cue doubles as Fogg's anchor; **Kept it** shows a short celebration (a message and a haptic). |
| Lally et al. 2010 (96 people, 84 days) | Average 66 days to feel automatic, range 18 to 254; the study did not pin down how much missing matters | Habit week stays a week but "Keep going" is the default after it; copy never claims "21 days". |
| Self-compassion after lapses (dieting studies, 2023; self-reported) | Kindness after a slip goes with less distress and more felt control, but not shown to stop the next slip | **Never miss twice** wording: a missed day says "One miss is fine. Back on tomorrow." and the next reminder says so after a miss. No punishing streak language. |
| Dai, Milkman & Riis 2014 and 2015 (field studies) | Goal-setting and effort rise after "fresh start" dates: a new week, month, a birthday | A **fresh-start review** every Sunday evening and Monday morning. |
| GTD weekly review (David Allen; practitioner advice, no controlled trials found) | A weekly look back and plan is the habit that keeps a system alive | The fresh-start review is that weekly review: last week in numbers, pick the week's habit and one intention. |
| Emmons & McCullough 2003 and later | Gratitude lists help well-being; whether daily or weekly is better is not settled (some evidence for weekly, from adaptation) | Keep daily by the user's choice. Add a **look back**: an earlier gratitude line is shown after writing today's. |
| Micro-break meta-analysis (22 studies, 2022) | Short breaks give a small gain in vigour and less fatigue, not in task performance | The **break** button after a session; it is optional and never blocks. |
| Cal Newport, Deep Work (book) | A shutdown ritual and time blocking | Already covered by the evening "plan tomorrow" reminder and the Wrap up screen; nothing new. |

Temptation bundling (Milkman, Minson & Volpp) and the Pomodoro technique itself were looked at and left out: the first needs content Focus does not have, the second has no direct evidence and Focus already offers any length.

**Further reading and listening** (for the user, not built into the app; not checked for accuracy beyond the titles): *Atomic Habits* (James Clear), *Tiny Habits* (BJ Fogg), *Deep Work* (Cal Newport), *Getting Things Done* (David Allen); the blogs jamesclear.com and Farnam Street; the podcasts *The Happiness Lab*, *Hidden Brain* and *Deep Questions*.

## Fresh-start review

- **When:** Sunday from 6pm and Monday until noon, once a week, as a card at the top of the practices slot, with one reminder at Sunday 6pm. (call)
- **Shows:** last week: focus time and sessions, to-dos done, stretches done, gratitude days, reviews done, habit kept/missed.
- **Asks:** pick (or keep) this week's habit, and write one intention for the week (one line, optional).
- **Saved** by week and shown on the Journey tab and the Monday day page.
- **Never blocks anything.** (call)
- Switch in Settings, on by default. (call)

## Habit cue and celebration

- New optional field in the habit picker: "When I ___" (80 characters). Shown on the habit card as "When I ___: ___".
- **Kept it** shows "Nice. That counts." with a light haptic. (call)
- After a missed day the card says "One miss is fine. Back on tomorrow." After two in a row it says "Start again today. Make it smaller if you need to." (call)

## Gratitude look-back

- After today's line is written, one earlier entry (random, at least a week old) appears under it: "A while ago: ...". Hidden until there is one. (call)

## Not included

New blocking, streak scores, badges, a quote or content library, user-written stretches.

## Order of work

1. Done button and break. 2. Bottom keypads. 3. Today layout. 4. Journey tab and Settings grouping. 5. Habit cue, celebration, never-miss-twice, gratitude look-back. 6. Fresh-start review. 7. Docs, build, install, TestFlight.
