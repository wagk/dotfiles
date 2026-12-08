---
name: agent-agenda
description: Use when the user asks to resume, continue, or check on earlier work from another session; when a task needs data collected over hours or days (monitoring, measuring trends, waiting for an intermittent fault to recur); when work should be picked up again at a later date; when the user asks to remember a task's state across sessions; or when a SessionStart message reports agent-agenda items due. TRIGGER when the user says "add to agent agenda ..." or "update agent agenda ..." (also with "the").
---
<!-- [SLOP] written by Claude (AI). -->

# Agent agenda

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 [RFC2119] [RFC8174] when, and only when, they appear in all
capitals, as shown here.

A global task tracker shared by agent sessions. Items can carry a due
time; due items are reported at session start. Design and rationale:
`DESIGN.md`. Below, `$S` is the store and `$K` this skill's directory:

```bash
S="${AGENT_AGENDA_DIR:-$HOME/.local/share/agent-agenda}"
K="$HOME/.claude/skills/agent-agenda"
```

## Store

```
$S/                    a jj repo
  .gitignore           *.lock
  todo.jsonl           items, one JSON object per line
  entries.jsonl        one record per entry (an investigation or project)
  log.jsonl            append-only log of every change
  <session-id>.lock    exists only while that session edits
  <topic>/README.md    Question, Context, Components, Check status, Interpreting
  <topic>/notes.md     Decisions, findings with evidence
  <topic>/scripts/     optional helpers
```

Record fields are defined in `$K/schema/*.schema.json`, and
`$K/scripts/check.sh` enforces them. In summary:

- item: `id` (`<topic>/<name>`), `entry`, `state` (`open`/`done`/`cancelled`),
  `due` (or null), `title`, `links`, `updated`, `updated_by`.
- entry: `topic`, `status` (`active`/`waiting-for-data`/`blocked`/`closed`),
  `question`, `updated`, `updated_by`.
- log: `ts`, `session`, `entry`, `item` (or null), `action`, `text`.

Rules:

- Timestamps MUST be UTC in the form `YYYY-MM-DDTHH:MM:SSZ`
  (`date -u +%Y-%m-%dT%H:%M:%SZ`). Show them to the user in local time.
- `updated_by` and `log.session` MUST be `$CLAUDE_CODE_SESSION_ID`.
- An item's `id` MUST NOT change; its prefix is the entry it was created in.
- Topics MUST be unique. Before creating an entry, check `entries.jsonl`
  while holding the lock.
- A topic MUST NOT be renamed unless the user explicitly asks.
- Links: if item A lists B in `links`, B MUST list A. Add both in the
  same edit.
- The outcome of a done or cancelled item goes in a log record's `text`.

## Editing protocol

Every change to the store MUST go through this script, run as **one**
Bash invocation: write it to a file, replace the examples in step 3,
and run it with `bash <file>`. Shell variables and `cd` do not carry over
between tool calls, so running the steps as separate commands loses the
lock and writes to the wrong directory.

```bash
#!/usr/bin/env bash
set -euo pipefail
S="${AGENT_AGENDA_DIR:-$HOME/.local/share/agent-agenda}"
K="$HOME/.claude/skills/agent-agenda"
sid="${CLAUDE_CODE_SESSION_ID:?CLAUDE_CODE_SESSION_ID is unset; do not edit the store}"
lock="$S/$sid.lock"
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# 0. Remove locks older than 10 min (left by interrupted sessions); logged in step 4.
broken="$("$K/scripts/check.sh" break-stale)"
# 1. Lock. 2. Check for other sessions' locks; on any, back off.
: > "$lock"
others="$(find "$S" -maxdepth 1 -name '*.lock' ! -name "$sid.lock")"
if [[ -n "$others" ]]; then rm -f "$lock"; echo "store busy: $others" >&2; exit 3; fi
# On exit: discard uncommitted edits (a no-op after a successful commit),
# remove temp files, release the lock.
trap 'jj -R "$S" restore >/dev/null 2>&1 || true; rm -f "$S"/*.new "$lock"' EXIT

# 3. Edit, with jq so JSON stays valid. Examples:
jq -nc --arg now "$now" --arg by "$sid" \
  '{id:"uplink-outages/review-2", entry:"uplink-outages", state:"open",
    due:"2026-12-12T01:00:00Z", title:"...", links:[], updated:$now, updated_by:$by}' >> "$S/todo.jsonl"
jq -c --arg now "$now" --arg by "$sid" \
  'if .id == "uplink-outages/review-1" then .state = "done" | .updated = $now | .updated_by = $by else . end' \
  "$S/todo.jsonl" > "$S/todo.jsonl.new" && mv "$S/todo.jsonl.new" "$S/todo.jsonl"

# 4. Log one record per change: what changed and why. Keep the lock-break loop.
jq -nc --arg now "$now" --arg by "$sid" \
  '{ts:$now, session:$by, entry:"uplink-outages", item:"uplink-outages/review-1", action:"done", text:"..."}' >> "$S/log.jsonl"
for b in $broken; do
  jq -nc --arg now "$now" --arg by "$sid" --arg b "$b" \
    '{ts:$now, session:$by, entry:null, item:null, action:"lock-break", text:("removed stale lock of session " + $b)}' >> "$S/log.jsonl"
done

# 5. Check (a failure exits, and the trap discards the edits).
"$K/scripts/check.sh"

# 6. Commit (--quiet drops jj's stderr status lines; errors still print). 7. Unlock (the trap).
jj -R "$S" --quiet commit -m "[SLOP] <what changed> (session $sid)" >/dev/null
```

- Exit 3 means another session holds the store. You MUST tell the user
  which session holds it and retry later. You MUST NOT loop waiting.
- If `check.sh` fails, the trap discards the edit. Fix the edit and run
  the script again.
- Stale locks (older than 10 min) are removed by step 0 and logged in
  step 4. `check.sh` and the session-start hook also report them.

**Contention caveat.** The lock is built for low contention. Each session
creates its own lock and then checks for others, so on any overlap every
session backs off. That keeps two sessions from editing at once (0
violations in stress tests), but sessions racing continuously can starve
each other: 8 sessions with no pause between attempts got 2 of 2400
attempts through. Do not retry in a tight loop.

## Commands

### "add to agent agenda <text>"

1. Take the action, and the time if one is given, from `<text>`. Resolve
   a relative time ("in 3 days", "friday") with `date -d`, store it as
   UTC, and show the user the local time.
2. If `<text>` gives no time and the item is meant to resurface, ask for
   one; do not pick a default. An item without a due time is fine for
   plain todo work.
3. Use the matching entry. If none matches, create one: an
   `entries.jsonl` record, `<topic>/README.md` with the context the
   conversation already holds, and `<topic>/notes.md`.
4. Follow the editing protocol, then show the user the record added.

### "update agent agenda <text>"

Record new information against the matching entry, under the editing
protocol:

- state changes (done, cancelled, reopened), with the outcome in the log;
- re-dating (`reschedule`), with the reason;
- findings and decisions in `<topic>/notes.md`, with evidence (a command
  and a summary of its output, or a path:line), plus a `note` log record.
  Findings are most-recent-first: insert each new finding at the top of
  the `## Findings` section, below its heading;
- a follow-up at a later time: a new item with `due`, linked to the item
  it follows.

## When the hook reports items

`hooks/agenda-due.sh` runs `scripts/check.sh due --hook` at session start.

1. You MUST tell the user about every due item and store problem in your
   first reply.
2. You MUST NOT act on an item until the user agrees, because the user
   started the session for some other purpose.
3. If the user declines or defers an item, you MUST reschedule it or
   cancel it with the reason, so that it does not reappear unchanged.

## Resuming

1. Read `entries.jsonl` and pick the entry that matches the request. If
   more than one could match, ask which.
2. Read `<topic>/README.md` and `<topic>/notes.md`. List the entry's items
   with `jq -c 'select(.entry == "<topic>")' todo.jsonl`, and its history
   with the same filter on `log.jsonl`.
3. Before claiming anything about current state, you SHOULD run the
   README's "Check status" commands.

## Before ending a session that touched an entry

Through the editing protocol, you SHOULD:
- record findings and the user's decisions, including options they
  declined, in `notes.md`;
- update item states and the entry's `status`;
- add a due item for when to look again, if the work waits on time.

## Closing an entry

Set its `status` to `closed`, put the conclusion at the top of
`notes.md`, and finish or cancel its open items. Leave the directory in
place.

## Improving this skill

If using this skill exposes a gap, an ambiguity, friction, or wasted
work, you SHOULD suggest a concrete improvement or optimisation to the
user, with the evidence that prompted it. You MUST NOT change this skill,
its scripts, or its hook without the user's agreement, because every
later session follows them.

Changes to this skill MUST be backwards compatible: a store that passed
`check.sh` before the change MUST still pass and keep its meaning,
without migration. New fields are optional, and readers ignore unknown
fields.

## Installation

`hooks/agenda-due.sh` is registered for `SessionStart` in
`llm/hooks.json`, which `link.sh` merges into `~/.claude/settings.json`.
Requirements: bash, coreutils (GNU `date`), jq, and jj for the store.
Tests: `tests/test-check.sh`.

[RFC2119]: https://www.rfc-editor.org/rfc/rfc2119
[RFC8174]: https://www.rfc-editor.org/rfc/rfc8174
