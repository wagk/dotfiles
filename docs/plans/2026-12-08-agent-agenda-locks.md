# agent-agenda: JSONL store, lock files, log -- Implementation Plan

<!-- [SLOP] written by Claude (AI). -->

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move the agent-agenda store to JSONL guarded by per-session locks, with a signed action log and a jq checker that also feeds the SessionStart hook.

**Architecture:** `todo.jsonl`, `entries.jsonl`, `log.jsonl` in a jj repo. `scripts/check.sh` (bash + jq) validates the store and lists due items. The hook calls it.

**Tech Stack:** bash, jq 1.7, GNU date, jj 0.47.1.

**Spec:** `llm/skills/agent-agenda/DESIGN.md`

## Global Constraints

- Dependencies are limited to bash, coreutils and jq.
- Store: `${AGENT_AGENDA_DIR:-$HOME/.local/share/agent-agenda}`. Identity: `$CLAUDE_CODE_SESSION_ID`.
- Timestamps are stored as `YYYY-MM-DDTHH:MM:SSZ`.
- `id` matches `^[a-z0-9-]+/[a-z0-9-]+$`. `state` is one of `open|done|cancelled`. `status` is one of `active|waiting-for-data|blocked|closed`.
- Unknown fields are allowed.
- New files carry `[SLOP]` where the format allows it (not in JSONL). Commits are `[SLOP]`.

## Review Focus

1. A malformed JSONL line: the hook reports which file failed, never stays silent.
2. A store with no `todo.jsonl` (fresh install): the hook is silent, rc 0.
3. A `done`/`cancelled` item with a past due: not reported.
4. A due time without seconds or with an offset: reported as invalid by `check.sh`.
5. An item whose `entry` is not in `entries.jsonl`: reported.

---

### Task 1: `check.sh` and the schemas

**Files:**
- Create: `llm/skills/agent-agenda/scripts/check.sh`, `llm/skills/agent-agenda/schema/{item,entry,log}.schema.json`
- Test: `llm/skills/agent-agenda/tests/test-check.sh`

**Interfaces:**
- Produces:
  - `check.sh [check]` prints one problem per line and exits 1 if there are any, 0 if none.
  - `check.sh due` prints due items, one per line: `<due local> <id> <title>`.
  - `check.sh due --hook` reads hook JSON on stdin and prints `hookSpecificOutput` JSON when anything is due or broken; otherwise it prints nothing.

- [ ] **Step 1:** Write `tests/test-check.sh`. It builds temp stores and asserts on output and exit codes for:
  - a valid store, which exits 0;
  - a duplicate id, an unresolved link, a missing backlink, a bad state, a bad id, a due without seconds, a due with an offset, an item whose entry is unknown, a duplicate slug in `entries.jsonl`, and a malformed line, each named in the output, exit 1;
  - `due` lists only open items with a past due;
  - `due --hook`: empty stdin gives event `SessionStart`; a missing store gives no output and rc 0; a malformed file appears in the context.
- [ ] **Step 2:** Run it. Expected: FAIL, because `check.sh` doesn't exist yet.
- [ ] **Step 3:** Write the three schemas (JSON Schema 2020-12, `additionalProperties: true`) and `check.sh`. Approach: run `jq -c . file` per file to detect parse failures and name the file; then `jq -s` programs for each rule. Get "now" from `date -u +%Y-%m-%dT%H:%M:%SZ`. Convert to local time for display with `date -d`.
- [ ] **Step 4:** Run the test. Expected: all ok, exit 0.

### Task 2: Hook and SKILL.md

**Files:**
- Modify: `llm/skills/agent-agenda/hooks/agenda-due.sh` (becomes `exec "$(dirname "$0")/../scripts/check.sh" due --hook`), `llm/skills/agent-agenda/SKILL.md`
- Delete: `llm/skills/agent-agenda/tests/hook-test.sh` (not created; nothing to delete if absent)

- [ ] **Step 1:** Rewrite `SKILL.md` to match DESIGN.md:
  - Layout and record fields, pointing to `schema/`.
  - The edit sequence as MUST, with exact commands: `: > "$CLAUDE_CODE_SESSION_ID.lock"`; `find . -maxdepth 1 -name '*.lock' ! -name "$CLAUDE_CODE_SESSION_ID.lock"`; appending with `jq -nc` (so agents never hand-escape JSON when adding a record); `scripts/check.sh`; `jj commit -m '... (session <id>)'`; `rm`.
  - Contention caveat: built for low contention; any conflict makes everyone back off, and 8 sessions racing got 2/2400; don't loop, tell the user and retry later.
  - Stale locks: `find . -maxdepth 1 -name '*.lock' -mmin +10`.
  - "add to agent agenda ..." and "update agent agenda ...".
  - Slugs: before creating an entry, check `entries.jsonl` under the lock (MUST); duplicates are disallowed. Renaming happens only on explicit user request (MUST NOT otherwise).
  - Links and backlinks.
  - Keep: Resuming, Starting, End of session, Closing, Improving, Backwards compatibility (from this version on), Installation.
- [ ] **Step 2:** Run `rg -n 'AGENDA\.md|INDEX\.md|LOG\.md|todo\.md' SKILL.md`. Expected: no matches, except in the migration note.
- [ ] **Step 3:** Run `bash tests/test-check.sh`, then `echo '{}' | hooks/agenda-due.sh` against a temp store with a due item. Expected: JSON context lists it.
- [ ] **Step 4:** Commit in dotfiles: `[SLOP] llm: agent-agenda: JSONL store, lock protocol, log, checker`.

### Task 3: Migrate the live store

**Files (store):** create `.gitignore`, `todo.jsonl`, `entries.jsonl`, `log.jsonl`, `uplink-outages/notes.md`; delete `AGENDA.md`, `INDEX.md`, `uplink-outages/todo.md`.

- [ ] **Step 1:** Take the lock with the new protocol.
- [ ] **Step 2:** Convert the items:
  - the 2 AGENDA items and every open and done todo item become `todo.jsonl` records. Convert due times to UTC Z, keep the original IDs where they make sense, and link each agenda item to the todo item it reviews, with backlinks.
  - the INDEX line becomes an `entries.jsonl` record.
  - the Decisions and evidence go into `notes.md`.
- [ ] **Step 3:** Append a `migrate` log record.
- [ ] **Step 4:** Run `check.sh` (expected: exit 0), then `check.sh due` (expected: empty before 2026-12-09T14:08:00Z).
- [ ] **Step 5:** `jj commit` with the session ID, then unlock.
