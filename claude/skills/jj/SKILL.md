---
name: jj
description: Use when working in a Jujutsu (jj) repository, performing version control operations, or translating Git workflows to jj equivalents. Covers commits, bookmarks, revsets, rebasing, conflicts, and Git interop.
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
jj squash -i             # Interactively select which changes to move to parent
jj split                 # Split @ into two sequential commits
jj abandon REV           # Remove commit, rebase descendants onto its parent

jj rebase -s REV -d DEST # Rebase REV and descendants onto DEST
jj rebase -r REV -d DEST # Rebase only REV (not descendants) onto DEST
jj absorb                # Auto-distribute changes into ancestor stack

jj bookmark create NAME  # Create bookmark at @ (alias: jj b c NAME)
jj bookmark move NAME    # Move bookmark (alias: jj b m NAME)
jj bookmark set NAME     # Create or update bookmark
jj bookmark list         # List bookmarks (alias: jj b l)

jj git fetch             # Fetch from remote
jj git push              # Push tracking bookmarks
jj git push -c @         # Push current change (auto-creates bookmark)
jj git clone URL         # Clone Git repo

jj undo                  # Undo last operation
jj op log                # Show operation history
```

### Revsets (Revision Selection)

| Expression           | Meaning                                                  |
|----------------------|----------------------------------------------------------|
| `@`                  | Working-copy commit                                      |
| `@-`                 | Parent of working copy                                   |
| `@--`                | Grandparent                                              |
| `x-`                 | Parents of x                                             |
| `x+`                 | Children of x                                            |
| `::x`                | Ancestors of x (inclusive)                               |
| `x::`                | Descendants of x (inclusive)                             |
| `x..y`               | Ancestors of y, not ancestors of x (like Git's `x..y`)   |
| `x::y`               | Descendants of x that are ancestors of y (ancestry-path) |
| `x \| y`             | Union                                                    |
| `x & y`              | Intersection                                             |
| `~x`                 | Complement (everything not in x)                         |
| `bookmarks()`        | All local bookmark targets                               |
| `remote_bookmarks()` | All remote bookmark targets                              |
| `trunk()`            | Default branch (main/master@origin)                      |
| `mine()`             | Commits authored by current user                         |
| `description(pat)`   | Commits matching description pattern                     |
| `author(pat)`        | Commits matching author pattern                          |
| `empty()`            | Commits with no file changes                             |
| `conflicts()`        | Commits with unresolved conflicts                        |
| `heads(x)`           | Commits in x with no descendants in x                    |
| `roots(x)`           | Commits in x with no ancestors in x                      |
| `fork_point(x)`      | Common ancestor(s) of commits in x                       |
| `mutable()`          | All mutable (non-immutable) commits                      |
| `immutable()`        | All immutable commits                                    |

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

# Interactive rebase (move parts of a commit)
jj squash -i -r REV           # Move parts of REV into its parent
jj split -r REV               # Split REV into two commits

# Reorder commits
jj rebase -r CHILD -d NEW_PARENT

# Create feature branch and push
jj new trunk()
jj describe -m "my feature"
jj bookmark create my-feature
# ... work ...
jj git push -b my-feature

# Update from upstream
jj git fetch
jj rebase -d trunk()          # Rebase current work onto latest trunk
```

## Custom Templates Warning

Users can configure custom templates that change the output format of `jj log`, `jj show`, `jj status`, `jj op log`, and other commands. The config keys are:

- `templates.log` -- changes `jj log` output
- `templates.show` -- changes `jj show` output
- `templates.log_node` -- changes graph node symbols
- `templates.op_log` -- changes `jj op log` output
- `templates.op_log_node` -- changes op graph node symbols
- `templates.git_push_bookmark` -- changes auto-generated bookmark names from `jj git push -c`
- `revset-aliases` -- changes what revsets like `trunk()` and `immutable_heads()` resolve to
- `revsets.log` -- changes the default revset for `jj log` (what shows without `-r`)
- `ui.default-command` -- changes what bare `jj` runs

**When parsing jj output, never assume the default template format.** The fields, ordering, separators, and symbols may all differ from defaults. Instead:
- Read the actual output and adapt to what is present
- Use `--template` / `-T` to force a known template when you need structured output (e.g., `jj log --no-graph -r @ -T 'change_id ++ "\n"'`)
- Use revsets and flags for filtering rather than parsing log output
- Check `jj config list templates` to see active template overrides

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
