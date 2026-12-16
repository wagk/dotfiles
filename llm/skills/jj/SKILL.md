---
name: jj
description: >
    Use when working in any repository that contains a .jj
    directory, performing jj version control operations, committing,
    branching, rebasing, or translating Git workflows to jj
    equivalents. TRIGGER when the CLAUDE.md or instructions mention jj
    or jujutsu , or when the user references jj commands or concepts
    such as changesets.
---

# Using Jujutsu (jj)

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 [RFC2119] [RFC8174] when, and only when, they appear in all
capitals, as shown here. This applies to SKILL.md, jj-reference.md,
and git-to-jj.md.

## Overview

Jujutsu (jj) is a version control system (VCS) with a Git-compatible backend. It tracks **changes** (stable identity across rewrites) rather than just commits, auto-snapshots the working copy, stores conflicts as first-class objects, and provides an operation log for full undo/redo.

Run `jj help` for command list. Run `jj help -k <keyword>` for topics: `tutorial`, `glossary`, `revsets`, `templates`, `filesets`, `config`, `bookmarks`.

## Commands Requiring User Approval

`jj run` executes an arbitrary command across revisions and rewrites history in bulk. Claude MUST obtain **explicit user approval** before using it. It is not unconditionally prohibited (unlike `jj git push`).

## Remote Modification: Prohibited

**Claude MUST NOT push to remotes.** `jj git push` in any form is explicitly denied. This includes:
- `jj git push`
- `jj git push -b BOOKMARK`
- `jj git push -c @`
- `jj git push --named ...`
- `jj git push --all`

Local operations (commit, rebase, bookmark create, workspace add, etc.) are permitted. Only the user may push.

## Using Workspaces for nontrivial investigations

If you need to perform a deep dive on a jj repository, you SHOULD
create a temporary workspace and perform investigations there. This unblocks
the user from working concurrently in his workspace.

All such workspaces you create MUST:
- Be prefixed with `claude`.
- Be created in a temporary directory
- Be cleaned up once the investigation is done.

Workspaces in the session scratch directory MAY be removed without
asking, using the plain form `jj workspace remove NAME` (no flags,
pipes, or `&&`). A PreToolUse hook allows `jj workspace forget` and
`jj workspace remove` only for workspaces in the calling session's
scratch directory and denies every other use; any other workspace
needs user permission before it is removed.

Since v0.48, a bare `jj workspace add` starts from the closest
immutable ancestor, not from `@`'s parents. If the investigation
needs the user's mutable work, you MUST pass `-r` explicitly (for
example `-r @-`, or `-r REV` for the revision under study).

## Key Concepts (vs Git)

| Concept         | Git                            | jj                                                                                |
|-----------------|--------------------------------|-----------------------------------------------------------------------------------|
| Identity        | Commit hash only               | **Change ID** (stable) + Commit ID (changes on rewrite)                           |
| Working copy    | Separate from commits          | **IS a commit** (`@`), auto-snapshotted                                           |
| Staging area    | `git add` required             | None -- all changes auto-tracked                                                  |
| Branches        | `git branch`                   | **Bookmarks** (`jj bookmark` / `jj b`)                                            |
| HEAD            | Points to branch or commit     | `@` = working-copy commit                                                         |
| Undo            | `git reflog` + manual recovery | `jj undo` / `jj op restore` (first-class)                                         |
| Conflicts       | Must resolve before commit     | **Stored in commits** -- work continues                                           |
| Rewrite history | `git rebase -i` (interactive)  | `jj squash`, `jj split`, `jj diffedit`, `jj rebase` (non-interactive, composable) |

## Quick Reference

See jj-reference.md in this directory for comprehensive command reference.
See git-to-jj.md in this directory for Git-to-jj translation table.

### Essential Commands

```
jj st                    # Status (working copy changes, conflicts)
jj log                   # Revision history (graph view)
jj log -r REVSET         # Filter log by revset expression
jj diff --git            # Diff of working-copy commit vs parent
jj show REV --git        # Show a specific revision's description + diff

jj new                   # Start new change on top of @ (like finishing current work)
jj new REV               # Start new change on top of REV
jj new A B               # Create merge commit with parents A and B
jj commit -m "msg"       # = describe + new (set message, start new change)
jj describe -m "msg"     # Set/update description of @ (or -r REV)

jj edit REV              # Set REV as working-copy commit (resume editing)
jj next / jj prev        # Navigate working copy to child/parent
jj squash                # Move @'s changes into parent (like git commit --amend)
jj split -m "msg" PATH   # Put PATH changes in first commit, rest in second (-m avoids the editor)
jj abandon REV           # Remove commit, rebase descendants onto its parent
jj file delete PATH -r REV  # Delete files from REV and rebase descendants; no checkout needed (v0.46+)
jj converge --no-interactive  # Resolve divergent changes automatically, or abort (v0.45+)

jj rebase -s REV -d DEST # Rebase REV and descendants onto DEST
jj rebase -r REV -d DEST # Rebase only REV (not descendants) onto DEST
jj absorb                # Auto-distribute changes into ancestor stack (supports -f/-t and paths)

jj bookmark create NAME  # Create bookmark at @ (alias: jj b c NAME)
jj bookmark move NAME    # Move bookmark (alias: jj b m NAME); moves backwards/sideways with a warning since v0.48
jj bookmark set NAME     # Create or update bookmark (same backwards/sideways behavior)
jj bookmark advance      # Advance closest bookmarks to @ (alias: jj b a)
jj bookmark list         # List bookmarks (alias: jj b l)

jj git fetch             # Fetch from remote (fetches tags too since v0.44)
jj git clone URL         # Clone Git repo
# NOTE: Claude MUST NOT run jj git push -- user only

jj run CMD -r REVSET     # Run CMD across revisions, rewriting each -- user approval REQUIRED (v0.43+)
jj run CMD -r REVSET --ignore-changes  # Read-only variant, rewrites nothing -- user approval still REQUIRED (v0.44+)

jj undo                  # Undo last operation
jj op log                # Show operation history
```

### Revsets (Revision Selection)

Key revset expressions: `@` (working copy), `@-` (parent), `@--` (grandparent), `x-` (parents), `x+` (children), `::x` (ancestors), `x::` (descendants), `x..y` (range), `x | y` (union), `x & y` (intersection), `~x` (complement), `trunk()`, `mine()`, `bookmarks()`, `mutable()`, `conflicts()`, `empty()`, `description(pat)`, `subject(pat)`, `author(pat)`, `commit_id(prefix)`, `fork_point(x)`, `merge_point(x)`, `builtin_log()`.

See jj-reference.md for the full revset reference with all functions, operators, and string patterns.

### Common Patterns

```sh
# See all commits (not just default view)
jj log -r ::

# Commits not yet pushed
jj log -r 'remote_bookmarks()..'

# My recent work
jj log -r 'mine() & mutable()'

# Search commit messages
jj log -r 'description("fix bug")'

# Resolve conflicts: create resolution commit, then squash into conflicted
jj new CONFLICTED_REV
# ... fix files ...
jj squash

# Move parts of a commit (jj squash -i and bare jj split open editors -- Claude cannot use)
jj split -m "msg" PATH -r REV # Put PATH in first commit, rest in second (non-interactive)

# Reorder commits
jj rebase -r CHILD -d NEW_PARENT

# Create feature branch
jj new trunk()
jj describe -m "my feature"
jj bookmark create my-feature
# ... work ...
# NOTE: push is user-only (jj git push -b my-feature)

# Update from upstream
jj git fetch
jj rebase -d trunk()          # Rebase current work onto latest trunk
```

## Custom Templates Warning

**When parsing jj output, Claude MUST NOT assume the default template format.** Users configure custom templates that change output format. Instead, Claude SHOULD:
- Use `-T` to force a known template for structured output (e.g., `jj log --no-graph -r @ -T 'change_id ++ "\n"'`)
- Use revsets and flags for filtering rather than parsing log output
- See jj-reference.md "Template Customization" section for details

## Diff Format: Always `:git`

**Claude MUST pass `--git` (equivalent to `--tool=:git`) to any command that prints a diff.** Claude MUST NOT rely on `ui.diff-formatter`; users point it at external tools (e.g. difftastic) whose output is not a parseable patch.

Applies to: `jj diff`, `jj show`, `jj log -p`, `jj evolog -p`, `jj interdiff`, `jj op show -p`, `jj op log -p`, `jj op diff -p`.

```sh
jj diff --git
jj show REV --git
jj log -p --git -r REV
```

Summary-only flags (`-s`, `--stat`, `--name-only`) need no `--git`.

## Common Mistakes

| Mistake                                           | Fix                                                                                                   |
|---------------------------------------------------|-------------------------------------------------------------------------------------------------------|
| Using `jj commit` thinking it's like `git commit` | `jj commit` = describe + new. Use `jj describe` to just set message.                                  |
| Forgetting to `jj new` after finishing work       | Working copy IS the commit. Changes keep amending `@`. Run `jj new` to start fresh.                   |
| Looking for `git add` equivalent                  | There is none. All changes are auto-tracked. Use `.gitignore` + `jj file untrack`.                    |
| Looking for `git stash`                           | Use `jj new` to start fresh work, then `jj edit` the old change to resume. Or use multiple bookmarks. |
| Trying `jj checkout BRANCH`                       | Use `jj new BOOKMARK` or `jj edit REV`.                                                               |
| Panicking at conflicts after rebase               | Conflicts are stored in commits. Work continues. Resolve at your pace.                                |
| Using commit IDs instead of change IDs            | Prefer change IDs (short alpha strings like `kntqzsqt`). They survive rewrites.                       |
| Using `jj revert -r REV` without placement        | `jj revert` now requires `-o`/`-A`/`-B`. Use `jj revert -r REV -o @` to place on top of `@`.         |
| Parsing `jj file search` as a filename list       | Since v0.44 it prints matched lines prefixed by path. Pass `--name-only` for paths alone.             |
| Assuming a repeated flag is an error              | Since v0.44 the last occurrence wins, so `jj log -n 5 -n 10` shows 10 and alias defaults are overridable. |
| Running `jj split PATH` without `-m`              | It opens an editor for the descriptions (one session since v0.46). Pass `-m` to stay non-interactive. |
| `jj undo` of another workspace's operation        | Since v0.46 it refuses. Use `jj op revert OP_ID`, or `--allow-cross-workspace` with user approval.   |
| chrono directives in `timestamp.format()`         | Since v0.47 jiff strftime: `%Z` is an abbreviation (`%:z` for offset); `%v`/`%+` removed.             |
| Using `jj workspace remove` to stop tracking      | Since v0.46 it deletes the workspace directory. Use `jj workspace forget` to keep the files.          |
| Expecting `jj workspace add` to start from `@-`   | Since v0.48 it starts from `heads(::@ & immutable())`, so mutable work is absent. Pass `-r @-` (or `-r REV`) to include it. |
| Relying on `--allow-backwards` as a safety check  | Since v0.48 `jj bookmark set`/`move` move backwards or sideways with only a warning; the flag is a no-op. Check the target first. |
