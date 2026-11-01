---
name: glab
description: Use when running the GitLab command-line interface (CLI) `glab` -- viewing or listing merge requests (MRs), reading MR diffs and comments, checking CI/CD pipeline status, reading job logs, downloading artifacts, listing issues, or calling the GitLab REST API with `glab api`. TRIGGER when the user mentions glab or the GitLab CLI, or asks about an MR, pipeline, job log, or issue from a shell and no dedicated GitLab tool covers it.
---

# Using glab

## Overview

`glab` is the GitLab CLI. It resolves the target project from the Git
remote of the current directory, or from `-R`.

Run `glab <command> --help` for flags. See glab-reference.md in this
directory for the command reference and verified output shapes.

> **Version note**: This skill was written against glab 1.67.0. Run
> `glab --version` before relying on flags listed here.

Command group aliases: `ci` = `pipe` = `pipeline`, `repo` = `project`,
`variable` = `var`, `schedule` = `sched` = `skd`, `config` = `conf`,
`stack` = `stacks`. Every rule below applies to the aliases too.

## Remote Modification: FORBIDDEN

**Claude must NEVER run these.** They move refs, merge code, delete
data, act under the user's review identity, or change credentials:

- `glab mr merge` / `glab mr accept`
- `glab mr approve`, `glab mr revoke` / `glab mr unapprove`
- `glab mr rebase` (rewrites the remote source branch)
- `glab mr create --fill`, `-f`, `--push`, `--create-source-branch` (all push or create remote branches)
- `glab mr checkout`, `glab stack *` (run `git checkout`/`git commit`/`git push` behind jj's back)
- Any `delete` / `del` subcommand, `glab securefile remove`, and `glab api` with method `DELETE`
- `glab repo transfer`
- `glab token create|revoke|rotate`, `glab auth login|logout`, `glab config set`

Pushing is user-only (see the jj skill).

## Commands Requiring User Approval

Anything that changes server state and is not forbidden above requires
**explicit user approval**, showing the exact command first. This list
is not exhaustive:

- `glab mr create|update|note|close|reopen|subscribe|unsubscribe|todo`, `glab mr for`
- `glab issue create|update|note|close|reopen|subscribe|unsubscribe`, `glab incident ...` writes
- `glab ci run|run-trig|retry|trigger|cancel`, `glab schedule run|create|update`
- `glab release create|upload`, `glab variable set|update`, `glab label create`
- `glab snippet create`, `glab repo create|fork|update|mirror|publish`
- `glab deploy-key add`, `glab ssh-key add`, `glab securefile create`, `glab alias set`
- `glab api` with `-X`/`--method`, `-F`/`--field`, `-f`/`--raw-field` or `--input`, including GraphQL (`glab api graphql -f query=...` is always a `POST`)

When creating an MR or issue, add `--label ai-generated`. Comments made
via `note` must state they are AI-generated.

These reads print secrets and also require approval:
`glab auth status -t`/`--show-token`, `glab variable get|export`,
`glab ci get --with-variables`. All other reads are unrestricted.

`settings.json` in this directory holds matching `deny`/`ask` rules to
merge into `~/.claude/settings.json`. Pattern matching is best-effort
(flag spelling, env-var prefixes); the rules above bind regardless.

## Selecting Host and Project

`glab` has a default host (`glab config get host`). A bare
`-R GROUP/PROJECT` goes to that host, not to the host you are
authenticated against, and fails with `404 Not Found`. Always include
the host:

```sh
glab auth status                       # Lists hosts and which are logged in
glab mr list -R HOST/GROUP/PROJECT
glab api -R HOST/GROUP/PROJECT projects/:id/merge_requests   # Placeholders resolve from -R
glab api --hostname HOST projects/GROUP%2FPROJECT            # Without -R: encode / as %2F
```

Outside a Git repository, repo-scoped commands and `glab api`
placeholders fail (`fatal: not a git repository`) unless `-R` is given.
Host-wide commands without `-R` (`glab repo search`, `glab user events`)
use the default host; `GITLAB_HOST=HOST` overrides it.

## jj Repositories

jj leaves Git in a **detached HEAD** state, and non-colocated jj repos
have no `.git` at all. Every `glab` command that defaults to "the current
branch" therefore fails:

```
ERROR: you're not on any Git branch (a 'detached HEAD' state).
```

Always name the branch (jj bookmark) or the MR explicitly:

| Intent                         | Command                                                     |
|--------------------------------|-------------------------------------------------------------|
| MR for a bookmark              | `glab mr view BOOKMARK` / `glab mr list -s BOOKMARK`        |
| Pipeline status for a bookmark | `glab ci status -b BOOKMARK`                                |
| Job log                        | `glab ci trace JOB_ID`                                      |
| Create MR (after user pushes)  | `glab mr create -s BOOKMARK -b TARGET -t ... -d ... --yes`  |
| Check out an MR locally        | `jj git fetch` then `jj new BOOKMARK@REMOTE`                |
| Clone                          | `jj git clone URL` (not `glab repo clone`)                  |

In non-colocated repos also pass `-R HOST/GROUP/PROJECT`.

## Non-Interactive Use

Claude has no TTY. Avoid commands that open an editor, a prompt, a
browser, or a terminal user interface (TUI):

| Avoid                               | Use instead                                         |
|-------------------------------------|-----------------------------------------------------|
| `glab ci view` (TUI)                | `glab ci get -p ID -F json` / `glab ci status -b B` |
| `glab ci status --live`             | `glab ci status -b B` (one shot)                    |
| `glab ci trace` without a job ID    | `glab ci trace JOB_ID`                              |
| `glab mr note N` (opens editor)     | `glab mr note N -m "..."`                           |
| `glab mr create` without `-t`/`-d`  | Pass `-t`, `-d`, `-s`, `-b`, `--yes`                |
| `--web` / `-w`                      | Print the `web_url` field from `-F json` output     |

Export `NO_PROMPT=1 NO_COLOR=1` to suppress prompts and colour.
`glab ci trace` output keeps raw ANSI escapes even with `NO_COLOR=1`.

## Structured Output

Prefer JSON piped through `jq` over parsing text. The output flag is
**not** consistent across commands:

| Command                                                              | JSON flag                                               |
|----------------------------------------------------------------------|---------------------------------------------------------|
| `mr list`, `mr view`, `ci list`, `ci get`, `repo view`, `issue view` | `-F json`                                               |
| `issue list`                                                         | `-O json` (`-F` there means details/ids/urls)           |
| `glab api`                                                           | None; JSON except `/trace` and `/raw` (raw text)        |

`glab api --paginate` emits **one JSON array per page**, concatenated.
Merge with `jq -s 'add'`.

## Common Patterns

```sh
# Open MRs I am reviewing
glab mr list -R HOST/G/P --reviewer=@me -F json | jq -r '.[] | "!\(.iid)\t\(.title)"'

# MR summary, diff and human comments (.Notes also holds system notes)
glab mr view 123 -R HOST/G/P -F json | jq '{iid, title, state, source_branch, detailed_merge_status}'
glab mr diff 123 -R HOST/G/P --raw
glab mr view 123 -R HOST/G/P -c -F json | jq '.Notes[] | select(.system | not) | {author: .author.username, body}'

# Latest pipeline on a branch, then its failed jobs, then a log
id=$(glab ci list -R HOST/G/P -r BRANCH -P 1 -F json | jq -r '.[0].id')
glab ci get -R HOST/G/P -p "$id" -F json | jq '.jobs[] | select(.status == "failed") | {id, name}'
glab ci trace JOB_ID -R HOST/G/P | tail -100
```

## Common Mistakes

| Mistake                                         | Fix                                                                                  |
|-------------------------------------------------|--------------------------------------------------------------------------------------|
| `-R GROUP/PROJECT` returns `404 Not Found`      | Default host differs. Use `-R HOST/GROUP/PROJECT`.                                   |
| `glab ci status` fails with detached HEAD       | jj repo. Pass `-b BOOKMARK`.                                                         |
| `glab ci get -b BRANCH` shows a tag pipeline    | It matches by commit SHA. Use `ci list -r BRANCH -P 1` then `ci get -p ID`.          |
| `glab issue list -F json` prints text           | Issue list uses `-O json`.                                                           |
| `jq` fails on `glab api --paginate` output      | Multiple arrays. Use `jq -s 'add'`.                                                  |
| `glab api -F key=val ENDPOINT` meant as a read  | `-F` switches to `POST`. Put query parameters in `ENDPOINT?key=val`.                 |
| `glab mr create --fill` to skip prompts         | `--fill` pushes. Pass `-t`/`-d`/`-s`/`-b`/`--yes` instead.                           |
| Counting `.Notes` as review comments            | Most are system notes. Filter `select(.system \| not)`.                              |
| Project path in `glab api` not encoded          | Use `-R HOST/G/P` with `:id`, encode `/` as `%2F`, or use the numeric project ID.    |
