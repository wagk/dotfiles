# Agenda skill

Pluggable sources (MCP tool, shell/API, subagent prompt) write into a
store; a separate optional sink step updates TODO.org or other files.
The skill never edits target files directly.

Decided so far:
- Store is plain text files. Unclear if it should be versioned (but if
  so it should use jj); one commit per run, after all sources
  finish (concurrent jj commits untested, so avoided).
- Full history kept as snapshots; deltas computed later, granularity TBD.
- Verification: integrity (schema/well-formedness) and provenance
  (source, query, fetch time, raw response) are built in. Re-checking
  against the live source is a separate manual command that only reports.
- Runs: manual or scheduled.
- Topic files are authoritative; shallow items are inlined into the run
  file and get no topic file.
- Layout leaning source-first so sources can run in parallel:
  =store/<source>/YYYY/MM/<UTC timestamp>.org= and
  =store/<source>/topics/<id>.org=


Open:
- Perhaps a Rust CLI that spins up a service that manages the store.
- Topic seen by several sources (e.g. a Jira ticket also mentioned in
  Slack): per-source topic files, or one shared topic file?
- Who decides shallow vs deep (source, fixed rule, or config), and how a
  shallow item gets promoted later.
- One file per run vs one per day.
- How a week view is produced now that weeks are not in the tree.
- What authoring a new source looks like (script, prompt file, config
  entry).


Future features:
- Compaction? plain text stores are nice but also unclear if it's
