---
name: jj
description: Use when working in any repository that uses Jujutsu (jj), including colocated jj+git repositories (which report as git repos but use jj for version control), performing jj version control operations, committing, branching, rebasing, or translating Git workflows to jj equivalents. TRIGGER when the CLAUDE.md or instructions mention jj or jujutsu, when a .jj directory exists, or when the user references jj commands.
---

# Using Jujutsu (jj)

## Overview

Jujutsu (jj) is a version control system (VCS) with a Git-compatible backend. It tracks **changes** (stable identity across rewrites) rather than just commits, auto-snapshots the working copy, stores conflicts as first-class objects, and provides an operation log for full undo/redo.

Run `jj help` for command list. Run `jj help -k <keyword>` for topics: `tutorial`, `glossary`, `revsets`, `templates`, `filesets`, `config`, `bookmarks`.

## Remote Modification: FORBIDDEN

**Claude must NEVER push to remotes.** `jj git push` in any form is explicitly denied. This includes:
- `jj git push`
- `jj git push -b BOOKMARK`
- `jj git push -c @`
- `jj git push --named ...`
- `jj git push --all`

Local operations (commit, rebase, bookmark create, workspace add, etc.) are permitted. Only the user may push.

## AI Attribution

When Claude creates or modifies jj artifacts, they must be clearly identifiable as AI-generated. This applies to:

- **Change descriptions**: Include `[ai]` prefix or `AI-generated` in the description.
  ```sh
  jj describe -m "[ai] Refactor auth module to use middleware pattern"
  jj commit -m "[ai] Add unit tests for parser"
  ```
- **Bookmarks**: Prefix with `ai/` when Claude creates them.
  ```sh
  jj bookmark create ai/fix-login-bug
  ```
- **Workspaces**: Prefix with `ai-` when Claude creates them.
  ```sh
  jj workspace add ../repo-test --name ai-test
  ```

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
jj diff                  # Diff of working-copy commit vs parent
jj show REV              # Show a specific revision's description + diff

jj new                   # Start new change on top of @ (like finishing current work)
jj new REV               # Start new change on top of REV
jj new A B               # Create merge commit with parents A and B
jj commit -m "msg"       # = describe + new (set message, start new change)
jj describe -m "msg"     # Set/update description of @ (or -r REV)

jj edit REV              # Set REV as working-copy commit (resume editing)
jj next / jj prev        # Navigate working copy to child/parent
jj squash                # Move @'s changes into parent (like git commit --amend)
jj split PATH            # Put PATH changes in first commit, rest in second
jj abandon REV           # Remove commit, rebase descendants onto its parent

jj rebase -s REV -d DEST # Rebase REV and descendants onto DEST
jj rebase -r REV -d DEST # Rebase only REV (not descendants) onto DEST
jj absorb                # Auto-distribute changes into ancestor stack (supports -f/-t and paths)

jj bookmark create NAME  # Create bookmark at @ (alias: jj b c NAME)
jj bookmark move NAME    # Move bookmark (alias: jj b m NAME)
jj bookmark set NAME     # Create or update bookmark
jj bookmark advance      # Advance closest bookmarks to @ (alias: jj b a)
jj bookmark list         # List bookmarks (alias: jj b l)

jj git fetch             # Fetch from remote
jj git clone URL         # Clone Git repo
# NOTE: jj git push is FORBIDDEN for Claude -- user only

jj undo                  # Undo last operation
jj op log                # Show operation history
```

### Revsets (Revision Selection)

Key revset expressions: `@` (working copy), `@-` (parent), `@--` (grandparent), `x-` (parents), `x+` (children), `::x` (ancestors), `x::` (descendants), `x..y` (range), `x | y` (union), `x & y` (intersection), `~x` (complement), `trunk()`, `mine()`, `bookmarks()`, `mutable()`, `conflicts()`, `empty()`, `description(pat)`, `subject(pat)`, `author(pat)`, `commit_id(prefix)`.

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
jj split PATH -r REV          # Put PATH in first commit, rest in second (non-interactive)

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

**When parsing jj output, never assume the default template format.** Users configure custom templates that change output format. Instead:
- Use `-T` to force a known template for structured output (e.g., `jj log --no-graph -r @ -T 'change_id ++ "\n"'`)
- Use revsets and flags for filtering rather than parsing log output
- See jj-reference.md "Template Customization" section for details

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
