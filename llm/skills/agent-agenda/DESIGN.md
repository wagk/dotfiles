# agent-agenda design

<!-- [SLOP] written by Claude (AI), from the design agreed with the user on 2026-12-08. -->

## Intent

A global task tracker that several agent sessions use at once. Goals:
no session overwrites another's edits; a log of what was done, by which
session, and why; every write attributed to a session; driven by
"add to agent agenda ..." and "update agent agenda ...", where an update
may schedule a follow-up; dated items surface in later sessions.

Non-goals: a CLI or service; multi-machine sync; enforcement against
agents that ignore the skill (the user accepts that risk).

Constraint: text files are the source of truth, and no tool beyond
bash, coreutils (GNU `date`), and `jq` may be assumed (user: sqlite3
must not be assumed present).

## Approaches considered

Concurrency:

1. One immutable JSON file per event, written by a CLI. Strongest; needs a tool.
2. Single append-only event log with flock. Corrupted by direct edits.
3. Plain files + per-session lock files + log + jj. **Chosen by the user.**

Item format: Markdown grammar (regex parsing, ID-position problems);
CSV (needs a real parser: Python, sqlite3, or Miller); TSV (shell-parsable,
but positional columns break on schema change); **JSONL, chosen by the
user**: parsed by `jq` (already a hook dependency), no content
restrictions, new fields are additive.

## Decisions

- **Store:** `${AGENT_AGENDA_DIR:-~/.local/share/agent-agenda}`, a jj repo:

  ```
  .gitignore          *.lock
  todo.jsonl          items; the agenda = open items with a due time
  entries.jsonl       one record per entry (replaces INDEX.md)
  log.jsonl           append-only action log (replaces LOG.md)
  <session-id>.lock   only while a session edits
  <topic>/README.md   Question, Context, Components, Check status, Interpreting
  <topic>/notes.md    Decisions, findings with evidence (replaces todo.md)
  <topic>/scripts/    optional helpers
  ```

  `entries.jsonl` and `log.jsonl` as JSONL: Claude's call, for one
  format and one checker.

- **Records** (schemas in `schema/*.schema.json`, documentation only:
  no validator is installed; `scripts/check.sh` enforces them with jq):
  - item: `id` (`<topic>/<name>`, `[a-z0-9-]+`), `entry`, `state`
    (`open`/`done`/`cancelled`), `due` (`YYYY-MM-DDTHH:MM:SSZ` or null),
    `title`, `links` (array of ids), `updated`, `updated_by`.
  - entry: `topic`, `status` (`active`/`waiting-for-data`/`blocked`/`closed`),
    `question`, `updated`, `updated_by`.
  - log: `ts`, `session`, `entry`, `item` (or null), `action`, `text`.
  - Timestamps are UTC `...Z` because jq's `fromdateiso8601` accepts only
    `%Y-%m-%dT%H:%M:%SZ` (tested, jq 1.7); fixed format makes due checks
    a string comparison. Displayed in local time.
  - Unknown fields are allowed, so later versions can add fields
    (backwards compatibility).

- **Lock protocol (user's design):** create own
  `$CLAUDE_CODE_SESSION_ID.lock`, then check for any other `*.lock`; on
  conflict every session deletes its own lock and backs off. No
  timestamp tie-break (ties would admit two sessions). Stress test:
  8 workers, no gaps: 0 violations, 2/2400 acquisitions (livelock);
  2 workers, 0-49 ms gaps: 0 violations, 370/400. Designed for low
  contention (user). Locks older than 10 min MAY be broken; breaking
  MUST be logged.

- **Edit sequence:** one bash script per change (shell state does not
  persist between agent tool calls): `check.sh break-stale`, lock, check
  for other locks, edit, append log record(s) (incl. one `lock-break`
  record, `entry: null`, per stale lock removed), `check.sh`, `jj commit`
  with `[SLOP]` and the session id, unlock. An EXIT trap discards
  uncommitted edits and releases the lock on any failure. `check.sh` and
  the hook also report stale locks (added after final review).

- **Identity:** `CLAUDE_CODE_SESSION_ID` in `updated_by`, `log.session`,
  and the commit message. It identifies a session, not a conversation
  (it changed within one conversation on 2026-12-08).

- **Topics (user):** unique across `entries.jsonl`; a session MUST check
  `entries.jsonl` under the lock before creating an entry, and
  `check.sh` reports duplicates. Topics MUST NOT be renamed unless the
  user explicitly asks; the rename procedure is left undefined until then.

- **Links:** `links` arrays; backlinks required; `check.sh` reports
  unresolved links and missing backlinks.

- **Hook:** `check.sh due --hook`: open items with `due <= now`, plus
  any check failure (a malformed line makes jq reject the whole file,
  so the hook reports that, never silence).

- **Migration:** existing Markdown items move into the JSONL files once.
  Backwards compatibility applies from this version on.
