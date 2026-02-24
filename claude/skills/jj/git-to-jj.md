# Git to Jujutsu Translation Guide

## Mental Model Shifts

### 1. The Working Copy IS a Commit

In Git, the working copy is separate from commits. You explicitly stage and commit. In jj, the working copy is always a commit (`@`). Every file change automatically amends `@`. There is no staging area.

**Consequence:** You don't "commit" work -- you **describe** it and then run `jj new` to start the next change. Or use `jj commit -m "msg"` which does both.

### 2. Change IDs vs Commit IDs

Every jj commit has two identifiers:
- **Change ID**: Stable across rewrites (e.g., `kntqzsqt`). Uses letters z-k.
- **Commit ID**: Changes when commit is rewritten (e.g., `5d39e19d`). Standard hex hash.

Always prefer change IDs when referring to commits in commands. They survive rebases, squashes, and other rewrites.

### 3. Bookmarks, Not Branches

jj calls what Git calls "branches" **bookmarks**. They are named pointers to commits. Key differences:
- There is no concept of a "current branch" or "checked-out branch"
- Bookmarks auto-move when their target commit is rewritten
- Bookmarks are abandoned (deleted) when their target commit is abandoned
- Remote bookmarks map directly to Git remote-tracking branches

### 4. Conflicts Are Data, Not Blockers

Git stops you when there are conflicts. jj stores conflicts directly in commits and lets you continue working. Descendants of conflicted commits inherit the conflict. You resolve conflicts at your leisure.

### 5. Operations and Undo

Every jj command that modifies the repo is an **operation** recorded in the operation log. You can undo any operation with `jj undo`, view the operation history with `jj op log`, and even restore to any previous state with `jj op restore`.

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
| `git rebase -i`             | No single equivalent                        | Use `jj squash`, `jj split`, `jj rebase`, `jj diffedit` |
| `git rebase ONTO`           | `jj rebase -d ONTO`                         | Rebases `@` onto ONTO                                   |
| `git rebase --onto NEW OLD` | `jj rebase -s OLD+ -d NEW`                  | Rebase descendants of OLD onto NEW                      |
| `git cherry-pick COMMIT`    | `jj new DEST` then `jj squash --from REV`   | Or: `jj duplicate REV` then `jj rebase`                 |
| `git revert COMMIT`         | `jj revert -r REV`                          | Creates reverse-diff commit                             |
| `git reset --soft HEAD~1`   | `jj squash`                                 | Moves changes into parent                               |
| `git reset --hard HEAD~1`   | `jj abandon @`                              | Drops current commit                                    |
| `git reset --hard COMMIT`   | `jj edit REV` then `jj abandon` descendants | Or use `jj op restore`                                  |
| `git commit --fixup COMMIT` | `jj absorb`                                 | Auto-distributes hunks to correct ancestors             |

### Merging

| Git                         | jj                              | Notes                                                        |
|-----------------------------|---------------------------------|--------------------------------------------------------------|
| `git merge BRANCH`          | `jj new @ BOOKMARK`             | Creates merge commit from two parent changes; @ and BOOKMARK |
| `git merge --squash BRANCH` | `jj squash --from REV --into @` | Squash changes into current                                  |

### Remote Operations

| Git                           | jj                                          | Notes                                      |
|-------------------------------|---------------------------------------------|--------------------------------------------|
| `git fetch`                   | `jj git fetch`                              |                                            |
| `git fetch REMOTE`            | `jj git fetch --remote REMOTE`              |                                            |
| `git pull`                    | `jj git fetch` then `jj rebase -d BOOKMARK` | No single pull command                     |
| `git push`                    | `jj git push`                               | Pushes tracking bookmarks                  |
| `git push -u origin BRANCH`   | `jj git push -b BOOKMARK`                   | Auto-tracks on push                        |
| `git push (current change)`   | `jj git push -c @`                          | Auto-creates bookmark like `push-CHANGEID` |
| `git push --force-with-lease` | `jj git push`                               | This is the default behavior               |
| `git remote add NAME URL`     | `jj git remote add NAME URL`                |                                            |
| `git remote -v`               | `jj git remote list`                        |                                            |

### Worktrees / Workspaces

| Git                                 | jj                                                            | Notes                                        |
|-------------------------------------|---------------------------------------------------------------|----------------------------------------------|
| `git worktree add PATH BRANCH`      | `jj workspace add PATH -r BOOKMARK`                           | Creates workspace with working copy on REV   |
| `git worktree add PATH`             | `jj workspace add PATH`                                       | Working copy shares parent(s) of current `@` |
| `git worktree add -b NEW PATH BASE` | `jj workspace add PATH -r BASE` then `jj bookmark create NEW` | Create workspace + bookmark                  |
| `git worktree list`                 | `jj workspace list`                                           |                                              |
| `git worktree remove PATH`          | `jj workspace forget NAME` then `rm -rf PATH`                 | `forget` only untracks; delete dir yourself  |
| `git worktree prune`                | *(not needed)*                                                | No equivalent of dangling worktrees          |
| `git worktree repair`               | `jj workspace update-stale`                                   | Fixes stale workspace after concurrent ops   |
| *(no equivalent)*                   | `jj workspace rename NEW`                                     | Rename the current workspace                 |

Key differences from `git worktree`:
- **Shared mutable history**: In Git, worktrees are isolated -- a rebase in one worktree doesn't affect another. In jj, all workspaces share the same repo state. A rebase in workspace A is immediately visible in workspace B (workspace B becomes stale and needs `jj workspace update-stale`).
- **No branch locking**: Git prevents two worktrees from checking out the same branch. jj has no such restriction -- each workspace has its own working-copy commit (`@`), and bookmarks are repo-wide.
- **Sparse patterns per workspace**: Each jj workspace can have independent sparse checkout patterns. New workspaces inherit from the creating workspace by default.
- **Workspace identity in log**: Other workspaces show up in `jj log` as `<name>@` (e.g., `build@`), so you can see what each workspace is working on.
- **Addressing other workspaces**: Use `<workspace_name>@` in revsets to refer to another workspace's working-copy commit.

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
| `git bisect`                | `jj bisect run CMD`             |                      |
| `git ls-files`              | `jj file list`                  |                      |
| `git grep PATTERN`          | `jj file search PATTERN`        |                      |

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

# Push for review
jj git push -b my-feature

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

# Push individual changes
jj git push -c CHANGE_ID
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
jj workspace add ../myrepo-test --name test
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

# Done with a workspace
jj workspace forget test          # Stop tracking
rm -rf ../myrepo-test             # Clean up files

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
