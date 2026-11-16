# Agenda skill

Pluggable sources (MCP tool, shell/API, subagent prompt) write into a
store; a separate optional sink step updates TODO.org or other files
(see Open: Sink). The skill never edits target files directly.

Decided so far:
- Store is plain text files.
- Runs: manual or scheduled.
- Scripts are Rust single-file scripts run with `cargo +nightly -Zscript`;
  dependencies and `package.edition` pinned in the `---cargo` frontmatter.
- Verification: integrity (schema/well-formedness) and provenance
  (source URI incl. query, fetch window, `run_id` timestamp) are built in (`validate.rs`, run records).
  Re-checking against the live source is a separate manual command that
  only reports (not yet in the design below).
- One store file per run per source; sources run in parallel.
- A week (or any) view is a read over a window (`summarize` mode).
- A new source is a connector directory (see Connectors).


Open:
- Perhaps a Rust CLI that spins up a service that manages the store,
  instead of per-invocation scripts.
- History: full snapshots with deltas computed later (granularity TBD),
  or only deltas since the watermark (design: Goal, Datastore)?
- Format: `.org`, or `.jsonl`/`.json` (design: Datastore)?
- Layout: source-first
  =store/<source>/YYYY/MM/<UTC timestamp>.org=, or date-first
  =changes/YYYY/MM/DD/<run_id>--<enc-id>.jsonl= (design: Datastore)?
- Topics: authoritative topic files (=store/<source>/topics/<id>.org=),
  shallow items inlined into the run file with no topic file; the design
  has no topics. If kept:
  - Topic seen by several sources (e.g. a Jira ticket also mentioned in
    Slack): per-source topic files, or one shared topic file?
  - Who decides shallow vs deep (source, fixed rule, or config), and how
    a shallow item gets promoted later.
- Versioning: jj with one commit per run, after all sources finish
  (concurrent jj commits untested, so avoided), or immutable unversioned
  files (design: Datastore)?
- Provenance: keep the raw response, or a connector-defined `payload`
  subset (design: Volume, ~20 KB per Jira issue)?
- Sink: optional step of this skill, or a separate consumer skill
  (design: Goal)?
- Rust crates for JSON Schema and YAML in `validate.rs`.
- `validate.rs` canonicalization MUST reproduce the `canon.py` results
  (Python probe) in Canonical form.


Future features:
- Compaction? plain text stores are nice but also unclear if it's


# [SLOP] agenda design (adapted from claudefiles/.claude/specs/2026-11-13-change-feed-design.md)

## `agenda` skill — design

Status: draft, awaiting approval. Date: 2026-11-13 (UTC).

## Goal

Download changes since the last run from user-chosen sources into a local
store of plain-text files. In v1 every source is fetched by a **subagent**
following the instructions of its **connector**. A single script,
`validate.rs`, checks inputs and outputs. It never fetches or writes
store data. Summarizing a window is a read over the store.

Out of scope: reconciliation with `~/TODO.org` or any planner (left to a
consumer skill; see Open: Sink).

## Parameters

| Parameter | Default                              | Notes                                            |
| --------- | ------------------------------------ | ------------------------------------------------ |
| `config`  | `~/.config/agenda/config.yaml`       | Owned by the user, defined elsewhere; read-only. |
| `store`   | `~/.local/share/agenda/`             | Directory; created on first run.                 |
| `only`    | all sources                          | Source URI(s) or connector name(s) to refresh.   |
| `since`   | per-source watermark, else now - 24h | Override, ISO 8601 with timezone.                |

## Collect flow

1. **Main agent**
   - Runs `validate.rs config`. On failure, stop and print the errors.
   - Computes each selected source's `since` (watermark, below).
   - Generates one `run_id` (UTC timestamp).
2. **One subagent per source, in parallel.** Each:
   - reads its connector's `CONNECTOR.md`;
   - fetches using the tools it names;
   - writes records to `<store>/.staging/<run_id>/<enc-id>.jsonl`.
3. **The same subagent then checks and moves its file:**
   - It runs `validate.rs records <file> --source <uri> --since .. --until ..`.
   - **Pass:** `mv` the file to `<store>/changes/YYYY/MM/DD/<run_id>--<enc-id>.jsonl`, then write the run record (`status: ok`).
   - **Fail:** delete the staging file, then write the run record with `status: failed` and the validator output as `error`.
   - Either way, the run record goes to `<store>/runs/YYYY/MM/DD/<run_id>--<enc-id>.json` and is checked with `validate.rs run`.
4. **Main agent** prints `source | since | until | records | ignored | status`
   from this run's run records using `jq`.

`<enc-id>` is `source_id` percent-encoded as in Canonical form. Staging lives inside the store,
so `mv` is a same-filesystem `rename` and therefore atomic.

## Connectors

### Loading

Connectors are loaded from, in order:

1. `<skill>/connectors/<name>/` (built-in)
2. `~/.config/agenda/connectors/<name>/` (user)

A name present in both is a hard error. To change a built-in connector
without editing the skill, copy it under a new name. Run records log the
resolved connector path and version.

### Connector API (specified in `references/connector-api.md`)

A normative specification using BCP 14 key words. `validate.rs
connectors` checks every loaded connector against it. A connector is one
directory:

```
<name>/
  CONNECTOR.md          # frontmatter + subagent instructions
  source.schema.json    # JSON Schema for a decoded source URI of this connector
  bin/                  # optional helper scripts the subagent may call
```

`CONNECTOR.md` frontmatter:

```yaml
name: jira
version: 1                     # bump on any change to instructions, kinds, or bin/
api: 1                         # connector API version implemented
requires: [glab]               # tools/binaries the instructions use; checked for presence
kinds: [created, updated, status_changed, commented]
selectors:
  me:    {identity: [],  windowed: true}
  issue: {identity: [],  windowed: true}
  jql:   {identity: [q], windowed: true}
```

- `identity`: params that form the source ID. All other declared params
  are options.
- `windowed: false`: the upstream has no time filter (e.g. GitLab
  `/todos`), so `validate.rs records` does not require `at` to lie
  within `[since, until]`.

The `CONNECTOR.md` body MUST specify, for each selector:

- which tool, command, or `bin/` script to call, and with which arguments,
  as a function of the decoded URI, `since`, and `until`;
- the mapping from upstream fields to record fields (`item_id`, `kind`,
  `at`, `actor`, `title`, `url`, `payload`);
- pagination, and how to report `upstream_total`.

Adding or updating a connector touches only its directory.

**Tool restriction is advisory.** The Agent tool takes no per-call tool
allowlist. Tools come from the agent type definition. In v1, `requires`
is only checked for presence, and the subagent is told to use only those
tools. Enforcing it would need one agent type per connector.

### Built-in connectors

| Connector    | Fetch via                     | Notes                                                                                                             |
| ------------ | ----------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| `jira`       | `bin/jira-search` (REST)      | `GET /rest/api/2/search`, `expand=changelog`, `fields=status,comment`. MCP `jira-search` once its `401` is fixed. |
| `confluence` | MCP `confluence-search`       | CQL `lastModified >= <since>`.                                                                                    |
| `gitlab`     | `glab api --paginate`         | Project MRs/commits/pipelines, `me` (`/events`), `todos` (`/todos`).                                              |
| `agent`      | tools named in the source URI | Generic; prompt from `prompt_file`.                                                                               |

**Jira, verified 2026-11-13** (read-only REST probe
`${TMPDIR:-~/tmp}/dsc-probe/jira_probe.py`, using the jira skill's token
loader, against `GET /rest/api/2/search?jql=key = PROJ-123&fields=status,updated,comment&expand=changelog`):

- One call returns the changelog (15/15 histories; changed fields included
  `status`, `assignee`, `priority`, `labels`) and the comments (4/4).
- The payload was 19949 B for a single issue.
- Each history and comment block carries `total` and `maxResults`. The
  connector MUST fall back to a paged `/rest/api/2/issue/<key>?expand=changelog`
  when `total > len`. A larger issue was not tested.
- `search_jira.py` (jira skill) hardcodes `expand=names,schema`, so it
  cannot fetch the changelog. Hence `bin/jira-search`, the probe rewritten
  as a Rust `-Zscript` helper.
- By default `payload` holds only the matching history entry or comment;
  `details=true` keeps comment bodies and full changelog items.

**GitLab, verified 2026-11-13** (`${TMPDIR:-~/tmp}/dsc-probe/gl_probe.sh`,
`size.py`; project `group/subgroup/project`, since
2026-11-11T00:00:00Z):

| Endpoint                                      | n  | mean B | max B | Server filter honoured |
| --------------------------------------------- | -- | ------ | ----- | ---------------------- |
| `/todos?state=pending`                        | 82 | 4700   | 6341  | none (no time filter)  |
| `/events?after=2026-11-06`                    | 30 | 1121   | 2745  | n/a (date granularity) |
| `/projects/:id/merge_requests?updated_after=` | 5  | 3487   | 4678  | yes, 0 older rows      |
| `/projects/:id/repository/commits?since=`     | 2  | 1521   | 1950  | yes, 0 older rows      |
| `/projects/:id/pipelines?updated_after=`      | 11 | 375    | 383   | yes, 0 older rows      |

- `todos` is `windowed: false`, so every pending todo is fetched on every
  run (`item_id` = todo id, `at` = `created_at`).
- `/events?after=` has day granularity, so `created_at > since` is
  filtered by the subagent.
- The GitLab MCP tools take no time filter, hence `glab`.

**MCP from scripts, tested 2026-11-13**
(`${TMPDIR:-~/tmp}/dsc-probe/mcp_client_probe.py`). A script using the
`headersHelper` from `~/.claude.json` reached the gateway, initialized,
and listed 38 tools. The tool call returned upstream `401`. This is not
used in v1, but it is a route to deterministic MCP fetching later.

## Config file

Every source is a URI under the custom scheme `agenda` (scheme as
defined in RFC 3986 §3.1, https://www.rfc-editor.org/rfc/rfc3986#section-3.1):

```
agenda://<connector>/<selector>[/<value>][?<params>]
```

- **connector** (authority): which connector handles the source.
- **selector** (first path segment): `issue`, `jql`, `project`, `me`, ...
- **value** (rest of the path): e.g. `PROJ-123`, or a GitLab project path
  with its `/` kept (the value is always last).
- **params** (query): identity params and options, as declared by the
  connector.

**Source ID** = the canonical URI with option params removed. Toggling
`details` keeps the watermark. Editing the JQL makes it a new source.
Two entries with the same source ID is a validation error.

### Canonical form

- Scheme and connector are lowercase.
- Every path segment and param key/value is encoded with
  every byte outside the RFC 3986 unreserved set (`A-Za-z0-9-._~`)
  percent-encoded: a space is `%20`, never `+`.
- Params are sorted by key. No fragment.

`validate.rs config` re-serializes each entry and rejects it unless the
result is byte-identical. It prints the canonical form or the reason, plus
the decoded entry. Verified with `${TMPDIR:-~/tmp}/dsc-probe/canon.py`:

| Input                     | Result                                   |
| ------------------------- | ---------------------------------------- |
| raw spaces in `q`         | rejected, canonical form printed         |
| raw `&` (`"R&D"`)         | rejected, `bad query field: 'D%22'`      |
| raw `#` (`"C#"`)          | rejected, fragment not allowed           |
| `+` for space             | rejected, canonical form (`%20`) printed |
| unsorted parameters       | rejected, canonical form printed         |
| GitLab project path, `me` | accepted                                 |

`validate.rs uri` prints a canonical URI from parts, using the same code
the validator uses:

```
$ validate.rs uri jira jql q='project = PROJ AND text ~ "R&D"' details=true
agenda://jira/jql?details=true&q=project%20%3D%20PROJ%20AND%20text%20~%20%22R%26D%22
```

### URIs per built-in connector

| URI                                                     | Identity params | Options                                         |
| ------------------------------------------------------- | --------------- | ----------------------------------------------- |
| `agenda://jira/me`                                      |                 | `details`                                       |
| `agenda://jira/issue/<KEY>`                             |                 | `details`                                       |
| `agenda://jira/jql?q=<JQL>`                             | `q`             | `details`                                       |
| `agenda://confluence/me`                                |                 |                                                 |
| `agenda://confluence/page/<id>`                         |                 | `descendants`                                   |
| `agenda://confluence/space/<KEY>`                       |                 |                                                 |
| `agenda://gitlab/me`                                    |                 | `ignore_ref`, `ignore_project` (repeatable)     |
| `agenda://gitlab/todos`                                 |                 |                                                 |
| `agenda://gitlab/project/<path>`                        |                 | `track` (comma list; default all three streams) |
| `agenda://agent/<name>?prompt_file=<path>&tools=<list>` | `prompt_file`   | `tools`                                         |

Agent prompts live in files, because multi-line prompts don't fit in a
URI. `{since}`/`{until}` placeholders in the prompt file are substituted
at run time.

### Sample `config.yaml`

Generate each line with `validate.rs uri ...`; check the file with
`validate.rs config`. Placeholders are in `<angle brackets>`. All lines
without placeholders pass `canon.py`.

```yaml
# ~/.config/agenda/config.yaml
sources:
  # me-centric
  - agenda://jira/me
  - agenda://confluence/me
  - agenda://gitlab/me?ignore_project=<backup%2Frepo%2Fpath>&ignore_ref=master   # backup script pushes
  - agenda://gitlab/todos

  # GitLab projects
  - agenda://gitlab/project/group/subgroup/project
  - agenda://gitlab/project/<group/other-project>?track=merge_requests

  # Jira
  - agenda://jira/issue/PROJ-123?details=true
  - agenda://jira/jql?q=project%20%3D%20PROJ%20AND%20component%20%3D%20Backend

  # Confluence
  - agenda://confluence/page/<page-id>?descendants=true
  - agenda://confluence/space/SPACE

  # Agent
  - agenda://agent/team-decisions?prompt_file=~%2F.config%2Fagenda%2Fprompts%2Fteam-decisions.md&tools=mcp__confluence__confluence-search%2Cmcp__confluence__confluence-get-page
```

## `validate.rs`

The only script. It reads and checks, and never fetches or writes store
data. It is a Rust single-file script run with `cargo +nightly -Zscript`;
its dependencies (JSON Schema and YAML crates, choice open) and
`package.edition` are pinned in the `---cargo` frontmatter. It is
executable with shebang `#!/usr/bin/env -S cargo +nightly -Zscript`,
needs a nightly toolchain, and compiles on first run. Connectors with a
Rust `bin/` helper list `cargo` in `requires`. It exits non-zero on any
failure.

| Subcommand                                      | Checks                                                                                                                                                                                    |
| ----------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `config [--config P]`                           | Each entry is canonical, has a known connector and selector, passes `source.schema.json`, and has no duplicate source ID. Prints entries decoded.                                         |
| `connectors`                                    | Frontmatter fields, `api` version, `requires` present, `source.schema.json` is valid JSON Schema, no name collisions.                                                                     |
| `records <file> --source U --since T --until T` | Every line passes `record.schema.json`; `source` = U; `kind` is in the connector's `kinds`; `at` is within the window if `windowed`; `url` is present; no duplicate keys within the file. |
| `run <file>`                                    | Run record passes `run.schema.json`; for `status: ok`, the referenced change file exists and its line count = `records`.                                                                  |
| `uri <connector> <selector> [value] k=v...`     | Prints the canonical URI (the same canonicalizer `config` uses).                                                                                                                          |

## Datastore

Plain text, immutable files only. Nothing is appended to or rewritten after
it is moved into place, so there is no lock, no shared mutable file, and no
SQLite locking problem on NFS. Files sit in daily directories by **fetch
date (UTC)**, so they can be compressed or deleted by date.

```
~/.local/share/agenda/
  .staging/<run_id>/<enc-id>.jsonl                  # in flight; safe to delete when no run is active
  changes/2026/11/13/<run_id>--<enc-id>.jsonl       # change records, one file per source per run
  runs/2026/11/13/<run_id>--<enc-id>.json           # run record; completion marker
```

Change record (one line):

```json
{"source":"agenda://jira/issue/PROJ-123","connector":"jira","connector_version":1,
 "item_id":"PROJ-123","kind":"status_changed","at":"2026-11-12T10:30:47Z",
 "actor":"...","title":"...","url":"...","run_id":"2026-11-13T09:12:04Z",
 "payload":{...connector-defined subset of upstream JSON...}}
```

Run record:

```json
{"run_id":"2026-11-13T09:12:04Z","source":"agenda://jira/issue/PROJ-123",
 "connector":"jira","connector_version":1,"connector_path":"...",
 "since":"...","until":"...","upstream_total":12,"records":9,"ignored":3,
 "status":"ok","error":null,"changes_file":"changes/2026/11/13/....jsonl"}
```

Rules:

- **Completion marker.** A change file counts only if a run record with
  `status: ok` references it. Readers ignore orphans (e.g. a run killed
  between the `mv` and the run record).
- **Watermark** = the max `until` over run records with `status: ok` for
  the source ID; if there are none, now - 24h. Computed with:

  ```
  find <store>/runs -name '*.json' -print0 | xargs -0 cat \
    | jq -rs --arg id "<source ID>" '[.[] | select(.source==$id and .status=="ok")] | max_by(.until) | .until // empty'
  ```

- **Dedup at read time**, by key `(connector, item_id, kind, at)`.
  Overlapping windows and `windowed: false` sources produce duplicates
  across files, and readers collapse them (`jq -s 'unique_by([.connector,.item_id,.kind,.at])'`).
  `validate.rs records` only rejects duplicates within a single file.
- **Count check.** `records + ignored` MUST equal `upstream_total` when
  the upstream reports a total. The subagent sets `status: failed` on a
  mismatch.
- **Concurrency.** Two collects for the same source only produce extra
  files, which dedup collapses. No lock is needed.

### Volume

`${TMPDIR:-~/tmp}/dsc-probe/est.py`: the measured GitLab rates give about
5.9 MiB/year. Jira at an assumed (not measured) 10 issues/day would be
69.4 MiB/year if whole ~20 KB issues were stored. That is why `payload`
defaults to the matching history entry or comment. Per-run-per-source
files: about 10 sources at 1 run/day is about 3650 change files/year, plus
the same number of run records.

## Non-determinism (v1)

All records are produced by subagents.

- **What is deterministic:** canonical URIs, validation, file layout,
  watermark computation, and read-time dedup.
- **What depends on the model:** which calls are made, how fields are
  mapped, and whether every upstream item is transcribed.
- **Mitigations:**
  - `validate.rs records`/`run`: schema, window, kinds, required `url`,
    and line count;
  - the `upstream_total` check;
  - connector instructions that name exact calls and field mappings.
- **Path to more determinism:** move individual connectors to scripted
  fetch (`glab`/REST helpers piped straight to a file, or the MCP-from-script
  route above) without changing the store format.

## Skill modes

1. **collect** (default): the flow above.
2. **summarize** `[since] [until]`: read the change files referenced by
   `status: ok` run records whose `at` falls in the window, dedup, and
   write one line per item with a link. Every deduped record is accounted for.

## Layout

```
skills/agenda/
  SKILL.md                         # modes, collect flow, subagent prompt template
  scripts/validate.rs              # cargo -Zscript; deps in ---cargo frontmatter
  connectors/jira/{CONNECTOR.md,source.schema.json,bin/jira-search}
  connectors/{confluence,gitlab,agent}/{CONNECTOR.md,source.schema.json}
  references/connector-api.md      # normative connector API
  references/config.schema.json
  references/record.schema.json
  references/run.schema.json
  references/schema.md             # human reference: URI grammar, per-connector URIs, record/run formats
```

Symlinked into the agent skills directory, the same way as
other skills.

## Open questions

1. MCP upstream returns `401` (Jira MCP via Claude Code, even after
   `/mcp reconnect jira`; GitLab MCP via the script probe). This blocks
   the `confluence` connector, which is MCP-only, unless the credentials
   are fixed or it gets a REST helper like `jira`.
2. Tool restriction for subagents is advisory in v1. Is that acceptable,
   or should each connector get its own agent type definition?
