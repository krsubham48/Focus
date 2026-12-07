# Notion check for the morning to-dos

**Status: agreed with the user 2026-12-07.** Adds to the [morning check](2026-12-07-focus-morning-todos-design.md). Items marked **(call)** were not requested.

## Behaviour

- Optional, off until connected in Settings. Without it the button works as before.
- Connected, **My to-dos are created** asks Notion for the entry in the user's database whose **Date** is today, and unblocks only if its body has at least one to-do item with text. Items inside toggles or columns count. **(call)** The title and the checkbox fields are ignored.
- No entry, or no to-do item: a message, and apps stay blocked.
- Notion unreachable, key rejected, database not shared or no Date field: a message, and the PIN can unblock. **(call)**
- Setup: paste an access key and a link. Connecting checks that both work. Disconnecting takes the PIN. **(call)**
- The link is a database, or a page holding databases. The user keeps one database per month, on month pages under one page ("Streaks"), so the app opens the month page named for today ("Dec'26"), or else the three newest pages. A single day's page is refused. **(call)**

## Network and privacy

The only network use in Focus, and an exception to "no network calls" agreed by the user. Requests go to `api.notion.com` only, and only when connecting or confirming. The key and the linked ID are kept in the Keychain. Focus reads the linked page's list of pages and databases, today's entry and that entry's body, and stores none of it. The developer receives nothing.

## Approaches

| | Trade-off |
|---|---|
| **Notion's web API with the user's own key (chosen)** | Really checks; needs setup and a connection |
| Open Notion and look | iOS does not allow it |
| Button only | No setup, no proof |

## How

Requests and decisions are in `FocusCore`, with the transport passed in so they are tested without a network. Notion API version `2026-03-11`: page blocks to find the database, its data sources, a date filter, then the entry's blocks.
