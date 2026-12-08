---
name: agent-agenda
description: Use when the user asks to resume, continue, or check on earlier work from another session; when a task needs data collected over hours or days (monitoring, measuring trends, waiting for an intermittent fault to recur); when work should be picked up again at a later date; when the user asks to remember a task's state across sessions; or when a SessionStart message reports agent-agenda items due. TRIGGER when the user says "add to agent agenda ..." (or "add to the agent agenda ...").
---
<!-- [SLOP] written by Claude (AI). -->

# Agent agenda

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 [RFC2119] [RFC8174] when, and only when, they appear in all
capitals, as shown here.

A global, cross-session ledger for work that outlives one session, with
dated agenda items that later sessions pick up.
State lives outside any project, in `~/.local/share/agent-agenda/`
(overridable with `AGENT_AGENDA_DIR`).

## Layout

```
~/.local/share/agent-agenda/
  INDEX.md            one line per entry: `- [slug](slug/README.md) -- status -- one-line question`
  AGENDA.md           dated items; see Agenda
  <slug>/
    README.md         Question, Context, Components, Check status, Interpreting
    todo.md           Open, Decisions, Done
    scripts/          helper scripts the entry needs (optional)
```

The store directory SHOULD be under version control, so that edits by
different sessions can be reviewed and reverted. Each session that
changes the store SHOULD record its changes there as a new change.

## Agenda

`AGENDA.md` holds one item per line, in this grammar:

```
- [ ] <ISO 8601 timestamp with timezone> <slug>: <action>
- [x] <ISO 8601 timestamp with timezone> <slug>: <action> -- done <ISO 8601 timestamp>, <outcome>
```

Example:

```
- [ ] 2026-12-11T21:40+08:00 uplink-outages: run netmon-report and compare against mullvad_outages.py
```

- `hooks/agenda-due.sh` runs at session start. It reports open items
  whose timestamp is at or before now, and any open item it cannot parse.
- Items MUST follow the grammar exactly; the hook reports any other
  open (`- [ ] `) line as malformed. Other lines (headings, comments)
  are ignored.
- The timestamp is `YYYY-MM-DDTHH:MM[:SS[.fff]]` followed by `Z` or
  `+HH:MM` / `-HH:MM` (colon optional). The hook reports a date-only
  value, or one without a timezone, as malformed.
- `<slug>` is lowercase letters, digits and hyphens, and SHOULD name an
  entry in `INDEX.md`. The hook does not check this.
- Open items MUST start at column 0; the hook ignores indented lines.
- Items SHOULD be kept sorted by timestamp.

### "add to agent agenda <text>"

1. Take the action, and the time if one is given, from `<text>`. A
   relative time ("in 3 days", "friday") MUST be resolved to an
   absolute ISO 8601 timestamp with timezone using `date -d`, and the
   result shown to the user.
2. If `<text>` gives no time, you MUST ask for one; do not pick a default.
3. Use the matching `INDEX.md` entry's slug. If none matches, start a
   new entry (see Starting a new entry), capturing in its `README.md`
   the context the current conversation already holds.
4. Insert the item in timestamp order, then show the user the line added.

### When the hook reports items

1. You MUST tell the user about every due and malformed item in your
   first reply.
2. You MUST NOT act on an item until the user agrees, because the user
   started the session for some other purpose.
3. Once the user agrees, resume the entry (see Resuming) and carry out
   the action.
4. Afterwards, tick the item with its outcome, and add a follow-up item
   if more is needed.
5. If the user declines or defers an item, you MUST re-date it or tick
   it with the reason, so that it does not reappear unchanged.

## Links between items

Agenda items and `todo.md` items MAY link to each other, within one
entry or across entries.

- **ID:** an item gets an ID by ending its text with `{#<slug>/<name>}`.
  `<name>` is lowercase letters, digits and hyphens. IDs MUST be unique
  across the store.
- **Link:** an item links to another with `[[<slug>/<name>]]` anywhere in
  its text. A link MUST resolve to an existing ID.
- **Backlink:** if item A links to item B, item B MUST link back to A.
  Add both links in the same edit, giving A an ID if it has none.
- When ticking, moving, or deleting a linked item, keep its ID, and
  update or remove the links that point at it.

Example, one agenda item and the `todo.md` item it reviews:

```
- [ ] 2026-12-11T21:40+08:00 uplink-outages: review 3 days of data [[uplink-outages/collect-data]] {#uplink-outages/review-1}
- [ ] Collect data for 3 days [[uplink-outages/review-1]] {#uplink-outages/collect-data}
```

To list everything that links to an item:

```
rg -n -F '[[uplink-outages/collect-data]]' ~/.local/share/agent-agenda
```

## Resuming

1. Read `INDEX.md`, and pick the entry that matches the user's request.
   If more than one could match, ask which.
2. Read the entry's `README.md`, then its `todo.md`.
3. Before claiming anything about the entry's current state, you SHOULD
   run the README's "Check status" commands.
4. Work the open items in `todo.md`.

## Starting a new entry

1. Pick a kebab-case slug that names the question, not the tool.
2. Create `<slug>/README.md` and `<slug>/todo.md` with the sections in Layout.
3. Add a line to `INDEX.md`.
4. If the work needs a later check, add an item to `AGENDA.md`.

## Before ending a session that touched an entry

- You SHOULD update `todo.md`:
  - tick done items with their timestamp, and add new open items;
  - record each finding with its evidence (a command and a summary of
    its output, or a path:line);
  - record decisions the user made and options the user declined, so
    that the next session does not ask again.
- You SHOULD update the entry's status in `INDEX.md` to one of `active`,
  `waiting-for-data`, `blocked`, or `closed`.
- If the work waits on time (data collection, a recurrence, a deadline),
  you SHOULD add an `AGENDA.md` item for when to look again.
- Timestamps MUST be ISO 8601 with a timezone.

## Closing

1. Set the entry's status in `INDEX.md` to `closed`.
2. Write the conclusion at the top of `todo.md`.
3. Tick or remove the entry's open `AGENDA.md` items.
4. Leave the directory in place.

## Improving this skill

If using this skill exposes a gap, an ambiguity, friction, or wasted
work (in this file, the hook, or the store layout), you SHOULD suggest
a concrete improvement or optimisation to the user, with the evidence
that prompted it. You MUST NOT change this skill or its hook without
the user's agreement, because every later session follows them.

Upgrades to this skill (grammar, layout, hook) MUST be backwards
compatible: every store file that was valid before the upgrade MUST
stay valid and keep its meaning, without migration. New syntax MUST
therefore be optional, as IDs and links are.

## Installation

`hooks/agenda-due.sh` is registered for `SessionStart` in
`llm/hooks.json`, which `link.sh` merges into `~/.claude/settings.json`.

[RFC2119]: https://www.rfc-editor.org/rfc/rfc2119
[RFC8174]: https://www.rfc-editor.org/rfc/rfc8174
