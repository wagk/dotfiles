# Git to Jujutsu Translation Guide

Quick lookup for translating Git commands and workflows to jj equivalents. For jj-specific concepts (change IDs, bookmarks, conflicts-as-data, operations), see the "Key Concepts" table in SKILL.md.

## Command Translation Table

### Setup and Init

| Git                           | jj                               | Notes                                 |
|-------------------------------|----------------------------------|---------------------------------------|
| `git init`                    | `jj git init`                    | Creates colocated repo by default     |
| `git clone URL`               | `jj git clone URL`               | Colocated by default                  |
| `git clone URL --no-checkout` | `jj git clone URL --no-colocate` | Non-colocated: Git data inside `.jj/` |

### Day-to-Day Work

| Git                           | jj                             | Notes                                                     |
|-------------------------------|--------------------------------|-----------------------------------------------------------|
| `git status`                  | `jj st`                        | Also shows conflicts and bookmark info                    |
| `git add FILE`                | *(not needed)*                 | All changes auto-tracked                                  |
| `git add -p`                  | *(not needed)*                 | Use `jj split` or `jj squash -i` to separate changes      |
| `git rm FILE`                 | `rm FILE`                      | Deletion is auto-tracked                                  |
| *(no equivalent)*             | `jj file delete FILE -r REV`   | Delete from any revision, no checkout (v0.46+)            |
| `git commit -m "msg"`         | `jj commit -m "msg"`           | Or: `jj describe -m "msg"` then `jj new`                  |
| `git commit --amend`          | `jj squash`                    | Moves `@` changes into parent                             |
| `git commit --amend -m "msg"` | `jj describe -r @- -m "msg"`   | After `jj new`; or `jj describe -m "msg"` before `jj new` |
| `git diff`                    | `jj diff`                      | Diff of `@` vs parent                                     |
| `git diff --staged`           | *(N/A)*                        | No staging area                                           |
| `git diff HEAD~2..HEAD`       | `jj diff -r @--::@`            | Or: `jj diff --from @-- --to @`                           |
| `git show COMMIT`             | `jj show REV`                  | Shows description + diff                                  |
| `git log`                     | `jj log`                       | Graphical by default, shows change IDs                    |
| `git log --oneline`           | `jj log -r ::@ --no-graph`     | Adjust revset as needed                                   |
| `git log --all`               | `jj log -r ::`                 | Show all commits                                          |
| `git log FILE`                | `jj log -r 'files(FILE)'`      | Commits touching FILE                                     |
| `git log --author=NAME`       | `jj log -r 'author(NAME)'`     |                                                           |
| `git log --grep=PAT`          | `jj log -r 'description(PAT)'` |                                                           |
| `git blame FILE`              | `jj file annotate FILE`        |                                                           |

### Branching and Navigation

| Git                             | jj                                      | Notes                                         |
|---------------------------------|-----------------------------------------|-----------------------------------------------|
| `git branch NAME`               | `jj bookmark create NAME`               | Or: `jj b c NAME`                             |
| `git branch -d NAME`            | `jj bookmark delete NAME`               | Or: `jj b d NAME`                             |
| `git branch -m OLD NEW`         | `jj bookmark rename OLD NEW`            | Or: `jj b r OLD NEW`                          |
| `git branch -a`                 | `jj bookmark list --all`                | Or: `jj b l -a`                               |
| `git checkout BRANCH`           | `jj new BOOKMARK`                       | Creates new change on top                     |
| `git checkout BRANCH` (to edit) | `jj edit REV`                           | Directly edit the commit                      |
| `git checkout -b BRANCH`        | `jj new` then `jj bookmark create NAME` |                                               |
| `git switch -`                  | `jj edit REV`                           | Use change ID of previous work                |
| `git stash`                     | `jj new` (then later `jj edit PREV`)    | No separate stash needed; changes are commits |
| `git stash pop`                 | `jj edit STASHED_CHANGE_ID`             | Or `jj squash --from STASHED -t @`            |
| `git checkout -- FILE`          | `jj restore --from @- FILE`             | Restore file from parent                      |
| `git checkout HEAD -- FILE`     | `jj restore --from @- FILE`             | Same pattern                                  |

### Rewriting History

| Git                         | jj                                          | Notes                                                   |
|-----------------------------|---------------------------------------------|---------------------------------------------------------|
| `git rebase -i`             | `jj arrange` (TUI) or compose commands      | Use `jj squash`, `jj split`, `jj rebase`, `jj diffedit` |
| `git rebase ONTO`           | `jj rebase -d ONTO`                         | Rebases `@` onto ONTO                                   |
| `git rebase --onto NEW OLD` | `jj rebase -s OLD+ -d NEW`                  | Rebase descendants of OLD onto NEW                      |
| `git cherry-pick COMMIT`    | `jj duplicate REV -o DEST`                  | Or: `jj new DEST` then `jj squash --from REV`           |
| `git revert COMMIT`         | `jj revert -r REV -o @`                     | Creates reverse-diff commit on top of `@`               |
| `git reset --soft HEAD~1`   | `jj squash`                                 | Moves changes into parent                               |
| `git reset --hard HEAD~1`   | `jj abandon @`                              | Drops current commit                                    |
| `git reset --hard COMMIT`   | `jj edit REV` then `jj abandon` descendants | Or use `jj op restore`                                  |
| `git commit --fixup COMMIT` | `jj absorb`                                 | Auto-distributes hunks to correct ancestors             |
| `git rebase --exec CMD`     | `jj run CMD -r REVSET`                      | Runs CMD per revision, rewrites each; requires user approval (v0.43+) |
| `git rebase --exec CMD` (test only) | `jj run CMD -r REVSET --ignore-changes` | Read-only: runs per revision, rewrites nothing; still requires user approval (v0.44+) |
| `git filter-branch ...`     | `jj run SCRIPT -r REVSET`                   | Bulk scripted rewrites; use `-j N` for parallelism; requires user approval (v0.43+) |

### Merging

| Git                         | jj                              | Notes                                                        |
|-----------------------------|---------------------------------|--------------------------------------------------------------|
| `git merge BRANCH`          | `jj new @ BOOKMARK`             | Creates merge commit from two parent changes; @ and BOOKMARK |
| `git merge --squash BRANCH` | `jj squash --from REV --into @` | Squash changes into current                                  |

### Remote Operations

**Claude MUST NOT run any `jj git push` command -- user only.**

| Git                           | jj                                          | Notes                                      |
|-------------------------------|---------------------------------------------|--------------------------------------------|
| `git fetch`                   | `jj git fetch`                              | Fetches tags too since v0.44               |
| `git fetch REMOTE`            | `jj git fetch --remote REMOTE`              |                                            |
| `git fetch --tags`            | `jj git fetch`                              | Tags are fetched by default (v0.44+)       |
| `git fetch REMOTE 'refs/tags/v*'` | `jj git fetch -t 'v*'`                  | Fetch matching tags only (v0.44+)          |
| `git pull`                    | `jj git fetch` then `jj rebase -d BOOKMARK` | No single pull command                     |
| `git push`                    | `jj git push`                               | **User only**                              |
| `git push -u origin BRANCH`   | `jj git push -b BOOKMARK`                   | **User only**                              |
| `git push (current change)`   | `jj git push -c @`                          | **User only**                              |
| `git push --tags`             | `jj git push -t 'PATTERN'`                  | **User only**; tracked tags also go with `--all` (v0.44+) |
| `git push --force-with-lease` | `jj git push`                               | **User only** (default behavior)           |
| `git push` to several remotes | `jj git push --remote a --remote b`         | **User only**; or `git.push` array (v0.46+) |
| `git remote add NAME URL`     | `jj git remote add NAME URL`                |                                            |
| `git remote -v`               | `jj git remote list`                        |                                            |
| `git config remote.X.tagOpt`  | `remotes.X.fetch-tags = 'PATTERN'`          | `tagOpt` ignored since v0.44; `'~*'` disables tag fetching |
| *(no equivalent)*             | `jj tag track NAME@REMOTE`                  | Fetched tags are tracked by default (v0.44+) |
| *(no equivalent)*             | `jj tag untrack NAME@REMOTE`                | Stop tracking a remote tag (v0.44+)        |

### Worktrees / Workspaces

| Git                                 | jj                                                            | Notes                                        |
|-------------------------------------|---------------------------------------------------------------|----------------------------------------------|
| `git worktree add PATH BRANCH`      | `jj workspace add PATH -r BOOKMARK`                           | Creates workspace with working copy on REV   |
| `git worktree add PATH`             | `jj workspace add PATH -r @-`                                 | Bare form starts from closest immutable ancestor since v0.48 |
| `git worktree add -b NEW PATH BASE` | `jj workspace add PATH -r BASE` then `jj bookmark create NEW` | Create workspace + bookmark                  |
| `git worktree list`                 | `jj workspace list`                                           |                                              |
| `git worktree remove PATH`          | `jj workspace remove NAME`                                    | Snapshots, then deletes the dir (v0.46+)     |
| `git worktree remove PATH` (keep)   | `jj workspace forget NAME`                                    | Untracks only; files stay on disk            |
| `git worktree prune`                | *(not needed)*                                                | No equivalent of dangling worktrees          |
| `git worktree repair`               | `jj workspace update-stale`                                   | Fixes stale workspace after concurrent ops   |
| *(no equivalent)*                   | `jj workspace rename NEW`                                     | Rename the current workspace                 |

Key differences from `git worktree`:
- **Shared mutable history**: In Git, worktrees are isolated -- a rebase in one worktree doesn't affect another. In jj, all workspaces share the same repo state. A rebase in workspace A is immediately visible in workspace B (workspace B becomes stale and needs `jj workspace update-stale`).
- **No branch locking**: Git prevents two worktrees from checking out the same branch. jj has no such restriction -- each workspace has its own working-copy commit (`@`), and bookmarks are repo-wide.
- **Sparse patterns per workspace**: Each jj workspace can have independent sparse checkout patterns. New workspaces inherit from the creating workspace by default.
- **Workspace identity in log**: Other workspaces show up in `jj log` as `<name>@` (e.g., `build@`), so you can see what each workspace is working on.
- **Addressing other workspaces**: Use `<workspace_name>@` in revsets to refer to another workspace's working-copy commit.
- **Git worktrees underneath (v0.46+)**: In a colocated repo, `jj workspace add` also creates a Git worktree (control with `--[no-]colocate` and `git.colocate`), so `git` commands work inside the new workspace. `remove` deletes the worktree with the directory; `forget` unregisters the Git worktree (per the v0.46 release notes).
- **Per-workspace undo (v0.46+)**: `jj undo`/`jj redo` refuse to act on an operation from another workspace unless given `--allow-cross-workspace`.

### Undo and Recovery

| Git                         | jj                    | Notes                             |
|-----------------------------|-----------------------|-----------------------------------|
| `git reflog`                | `jj op log`           | Operation-level, not commit-level |
| `git reset --hard HEAD@{1}` | `jj undo`             | Undoes last operation             |
| (no equivalent)             | `jj op restore OP_ID` | Restore to any previous state     |
| (no equivalent)             | `jj redo`             | Redo after undo                   |

### Inspection

| Git                         | jj                              | Notes                |
|-----------------------------|---------------------------------|----------------------|
| `git log -p COMMIT`         | `jj show REV`                   | Or: `jj diff -r REV` |
| `git diff COMMIT1..COMMIT2` | `jj diff --from REV1 --to REV2` |                      |
| `git log --all --graph`     | `jj log -r ::`                  | Graph is default     |
| `git bisect`                | `jj bisect run --range GOOD..BAD CMD` | Uses `--range`  |
| `git ls-files`              | `jj file list`                  |                      |
| `git grep PATTERN`          | `jj file search -p PATTERN`     | Prints matched lines since v0.44; regex by default (v0.41+); `kind:pattern` for glob/substring |
| `git grep -l PATTERN`       | `jj file search -p PATTERN --name-only` | Paths only (v0.44+)                                     |
| `git grep -n PATTERN`       | `jj file search -p PATTERN -n`  | With line numbers (v0.44+)                                             |

## Workflows

### Feature Branch Workflow (Git-style)

```sh
# Start feature
jj git fetch
jj new trunk() -m "my feature"
jj bookmark create my-feature

# Work on it
# ... edit files ...
jj describe -m "implement widget"  # Update description as you go

# More commits in the feature
jj new -m "add tests"
# ... edit files ...
jj new -m "update docs"
# ... edit files ...

# Push for review (user only -- Claude cannot push)
# jj git push -b my-feature

# Update from upstream
jj git fetch
jj rebase -d trunk()

# After merge, clean up
jj bookmark delete my-feature
```

### Stacking Changes

```sh
# Create a stack of changes
jj new trunk() -m "refactor: extract helper"
# ... work ...
jj new -m "feat: use helper for feature X"
# ... work ...
jj new -m "feat: use helper for feature Y"
# ... work ...

# Go back and edit an earlier change
jj edit CHANGE_ID_OF_REFACTOR
# ... make fixes ...
# Descendants auto-rebase

# Or use absorb to auto-distribute fixes
jj new                    # On top of latest
# ... make fixes ...
jj absorb                 # Auto-sends each hunk to correct ancestor

# Push individual changes (user only -- Claude cannot push)
# jj git push -c CHANGE_ID
```

### Quick Fix to Earlier Commit

```sh
# Currently working on feature, need to fix an earlier commit
jj log                           # Find the change ID
jj new CHANGE_TO_FIX             # Create change on top of it
# ... make fix ...
jj squash                        # Squash fix into the target
jj edit ORIGINAL_WORKING_CHANGE  # Go back to where you were
# All intermediate commits were auto-rebased
```

### Handling Conflicts

```sh
# After a rebase that causes conflicts
jj log                           # See which commits have (conflict)
jj new CONFLICTED_REV            # Work on top of conflicted commit
# ... resolve conflict in files ...
jj squash                        # Squash resolution into conflicted commit
# Descendant conflicts may auto-resolve
```

### Working with Workspaces (Git Worktrees Equivalent)

```sh
# Create a workspace for running tests while you keep coding
jj workspace add ../myrepo-test --name test -r @-   # -r @- keeps your mutable stack (v0.48+ default is the closest immutable ancestor)
cd ../myrepo-test
jj log                           # Same repo, same history
# Run tests here while editing in the main workspace

# Create a workspace to review/test a specific change
jj workspace add ../review -r CHANGE_ID --name review
cd ../review
# Inspect, build, test the change in isolation

# Create a workspace for a separate feature
jj workspace add ../feature2 --name feature2
cd ../feature2
jj new trunk() -m "second feature"
jj bookmark create feature-2
# Work independently; changes are visible in all workspaces

# Back in main workspace -- see all workspace working copies
cd ../myrepo
jj log -r 'working_copies()'    # Show all workspace @ commits

# A workspace became stale after work in another workspace
cd ../myrepo-test
jj workspace update-stale        # Sync with latest repo state

# Done with a workspace (deletes ../myrepo-test; Claude MUST confirm with the user first)
jj workspace remove test

# List all active workspaces
jj workspace list
```

Common patterns:
- **Build/test workspace**: Keep one workspace for slow builds while coding in another
- **Review workspace**: Check out a colleague's change in a separate workspace to test it
- **Parallel features**: Work on independent features in separate directories
- **Sparse workspaces**: Use `--sparse-patterns=empty` then `jj sparse set --add src/module` for a workspace focused on one module

### Working with Colocated Repos

When `jj` and `git` share the same repo (default for `jj git clone` and `jj git init`):
- Both `.jj/` and `.git/` exist in the working directory
- You can use both `jj` and `git` commands
- `jj` auto-imports Git changes on each command
- After using `git` commands, run any `jj` command to sync
- Bookmarks map directly to Git branches
- Since v0.44, `jj git import`/`export` are no-ops here (the sync is automatic and the explicit commands raced); pass `--ignore-working-copy` to force one
- Since v0.47, `jj describe -r@`, `jj restore --into=@` and similar no longer reset the Git staging area; `jj new @-` still does
- Since v0.46, additional workspaces are colocated too (as Git worktrees); `jj git colocation status|enable|disable` works per workspace. Requires `git` 2.42.0+
