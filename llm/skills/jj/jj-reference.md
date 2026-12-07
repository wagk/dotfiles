# Jujutsu (jj) Command Reference

## Glossary

- **Change**: A commit as it evolves over time, identified by a stable **change ID**
- **Change ID**: Unique identifier using letters z-k (e.g., `kntqzsqt`). Survives rewrites.
- **Commit ID**: Standard hex hash. Changes when commit is rewritten.
- **Bookmark**: Named pointer to a commit (equivalent to Git branch)
- **Working-copy commit**: The commit `@` that reflects the working directory state
- **Revset**: Expression language for selecting sets of revisions
- **Operation**: A recorded mutation to the repo (enables undo/redo)
- **Trunk**: The main branch -- `trunk()` revset alias (typically `main@origin` or `master@origin`)
- **Immutable**: Commits that jj prevents rewriting (trunk, tags, untracked remote bookmarks and, since v0.45, untracked remote tags)
- **Colocated**: Repo where `.jj/` and `.git/` coexist (both jj and git commands work)
- **Divergent change**: A change ID pointing to multiple visible commits (usually a mistake; fix with `jj converge`)

## Commands

### Status and Inspection

#### `jj status` (alias: `jj st`)

Show working copy status: changes, parent, conflicts, conflicted bookmarks.

```sh
jj st                     # Full status
jj st PATH                # Status for specific path
```

When `@` is a merge commit, all parents are listed and the diff summary is rendered against the auto-merged parents (v0.42+).

#### `jj log`

Show revision history as a graph. Output format depends on user's `templates.log` config; default revset depends on `revsets.log` config.

```sh
jj log                    # Default: builtin_log() -- mutable revisions + trunk context
jj log -r ::              # All commits
jj log -r ::@             # Ancestors of working copy
jj log -r 'trunk()..@'    # Commits between trunk and working copy
jj log -r '@-'            # Just the parent
jj log -n 5               # Limit to 5 commits
jj log --no-graph         # Without graph lines
jj log -p                 # Include patches
jj log -T TEMPLATE        # Custom template
jj log --reversed         # Oldest first
```

Symbols in graph output (defaults -- customizable via `templates.log_node`):
- `@` = working-copy commit
- `○` = normal commit
- `◆` = immutable commit
- `×` = conflicted commit
- `~` = parents not shown

#### `jj diff`

Compare file contents between revisions.

```sh
jj diff                        # Working copy vs parent
jj diff -r REV                 # REV vs its parent
jj diff --from REV1 --to REV2  # Between two specific revisions
jj diff -s                     # Summary only (modified/added/deleted)
jj diff --stat                 # Histogram
jj diff --git                  # Git-format diff
jj diff --color-words          # Inline word-level diff (default)
jj diff PATH                   # Specific file(s)
```

#### `jj show`

Show commit description and changes. Accepts multiple revisions; outputs them sequentially (like `git show`) (v0.42+).

```sh
jj show                   # Show @ (working-copy commit)
jj show REV               # Show specific revision
jj show REV1 REV2         # Show multiple revisions sequentially (v0.42+)
jj show REV --no-patch    # Description only, no diff
jj show REV --reversed    # Show diff reversed (v0.42+)
jj show -T TEMPLATE       # Custom template
```

#### `jj interdiff`

Compare the diffs of two revisions (how do the changes differ?).

```sh
jj interdiff --from REV1 --to REV2
```

Since v0.48, `--from` and `--to` accept revsets that resolve to several revisions. Each side is treated as if its revisions were squashed into one.

#### `jj evolog`

Show how a change has evolved (previous versions of the same change ID).

```sh
jj evolog                 # Evolution of @
jj evolog -r REV          # Evolution of specific change
```

### Creating and Editing Changes

#### `jj new`

Create a new, empty change. This is the primary way to "finish" the current work and start something new.

```sh
jj new                    # New change on top of @
jj new REV                # New change on top of REV
jj new -m "message"       # With description
jj new A B                # Merge commit (two parents)
jj new --no-edit          # Create but don't switch to it
jj new -A REV             # Insert after REV (between REV and its children)
jj new -B REV             # Insert before REV (between REV and its parents)
```

#### `jj commit` (alias: `jj ci`)

Without path/`-i` args: equivalent to `jj describe` + `jj new`. With path/`-i` args: similar to `jj split` (selected changes stay in current commit, rest moves to new working-copy commit on top).

```sh
jj commit -m "message"        # Set message, start new change
jj commit -m "msg" PATH       # Only include PATH in current commit
jj commit -i                  # Opens diff editor (Claude cannot use)
jj commit --editor            # Force editor even with --message
```

#### `jj describe` (alias: `jj desc`)

Update the change description (commit message). Accepts revsets as positional args (default: `@`).

```sh
jj describe                   # Opens $EDITOR (Claude MUST use -m instead)
jj describe -m "message"      # Set directly (preferred for Claude)
jj describe -r REV            # Describe a different revision
jj describe REV1 REV2         # Describe multiple revisions (positional)
jj describe --stdin            # Read from stdin
jj describe --editor            # Force editor even with --message or --stdin
```

#### `jj edit`

Set a revision as the working-copy commit (directly edit it).

```sh
jj edit REV               # Make REV the working-copy commit
```

Any further file changes will amend REV directly. Generally, prefer `jj new` + `jj squash` over `jj edit` for safety.

#### `jj next` / `jj prev`

Navigate working copy through the commit graph.

```sh
jj next                   # Move to child (creates new empty change on child)
jj next 2                 # Move 2 levels down
jj next --edit            # Edit the child directly
jj prev                   # Move to parent
jj prev --edit            # Edit the parent directly
```

With several candidates they prompt for the target (Claude cannot answer). Since v0.47 the prompt takes a change ID prefix; the `q` choice was removed (cancel with EOF).

### Rewriting History

#### `jj squash`

Move changes from a revision into another revision.

```sh
jj squash                           # Move @ changes into @- (like git commit --amend)
jj squash -r REV                    # Move REV changes into REV's parent
jj squash -i                        # Opens diff editor (Claude cannot use)
jj squash --from REV                # Move from REV into @
jj squash --from REV --into DEST    # Move from REV into DEST
jj squash -k                        # Keep source (don't abandon empty result)
```

Experimental placement options (create a new commit instead of squashing into existing):
```sh
jj squash -o DEST                   # (Experimental) Squash onto DEST
jj squash -A REV                    # (Experimental) Insert squashed commit after REV
jj squash -B REV                    # (Experimental) Insert squashed commit before REV
```

#### `jj split`

Split a revision into two commits.

```sh
jj split                       # Opens diff editor (Claude cannot use bare form)
jj split -m "msg" PATH         # Put PATH in first commit, rest in second (non-interactive)
jj split PATH                  # Same, but opens $EDITOR for descriptions (Claude cannot use)
jj split -r REV                # Split a different revision (opens diff editor without PATH)
jj split -p                    # Split into parallel siblings instead of parent-child
jj split -m "msg" PATH -B REV  # Extract PATH into a new commit before REV; rest stays in place
```

`-m` sets the description of the selected (first) commit; the remaining commit keeps the original description. Since v0.46, without `-m` both descriptions are edited in a single editor session.

#### `jj absorb`

Automatically distribute changes into ancestor commits. Each hunk goes to the most recent ancestor that last modified those lines.

```sh
jj absorb                          # Absorb @ into mutable ancestors
jj absorb PATH                     # Only absorb changes to PATH
jj absorb -f REV                   # Absorb from a specific revision (default: @)
jj absorb -t REVSET                # Absorb into specific destinations (default: mutable())
jj absorb -i                       # Opens diff editor (v0.44+, Claude cannot use)
jj absorb --tool NAME              # Opens named diff editor (v0.44+, implies -i)
```

Since v0.44, `-i`/`--interactive` picks which hunks are considered for absorption -- useful to absorb only part of a commit without splitting it first. Unselected hunks stay in the source.

#### `jj converge` (v0.45+)

Resolve divergence by replacing the divergent commits of a change with a single new commit. Descendants are rebased onto it and local bookmarks on any divergent commit move to it. The result may contain file conflicts.

```sh
jj converge --no-interactive       # Use heuristics only; warn and change nothing if they are inconclusive
jj converge -r REVSET --no-interactive  # Limit the search space (default: revsets.converge = mutable() & divergent())
jj converge                        # May prompt for descriptions, parents or author (Claude cannot use)
```

Since v0.47 the interactive change prompt takes a change ID prefix; the `q` choice was removed and EOF exits with an error.

Exits successfully when there is no divergence. Review the result with `jj op show -p` and `jj evolog`; revert with `jj undo`.

#### `jj diffedit` (opens editor -- Claude cannot use)

Edit the changes in a commit using a diff editor (without checking it out). All forms open an interactive diff editor.

```sh
jj diffedit -r REV             # Edit REV's diff (opens editor)
jj diffedit --from REV1 --to REV2  # Edit diff between two revisions (opens editor)
```

#### `jj rebase`

Move revisions to different parents.

**Source modes** (what to move):
- `-s REV` (source): REV and all descendants
- `-b REV` (branch): Entire branch containing REV, relative to destination
- `-r REV` (revision): Only REV, reparenting its children to its parents

**Destination modes** (where to move):
- `-o REV` (`--onto`, alias: `-d`): Rebase onto REV
- `-A REV` (insert-after): Insert after REV, reparent REV's children
- `-B REV` (insert-before): Insert before REV, reparent onto REV's parents

```sh
jj rebase -d trunk()                # Rebase @ onto trunk (uses -b @ by default)
jj rebase -s REV -d DEST            # Rebase REV + descendants onto DEST
jj rebase -r REV -d DEST            # Rebase only REV onto DEST
jj rebase -s REV -d DEST1 -d DEST2  # Rebase onto merge of DEST1 and DEST2
jj rebase -r REV -A AFTER           # Insert REV after AFTER
jj rebase -r REV -B BEFORE          # Insert REV before BEFORE
jj rebase --skip-emptied            # Abandon commits that become empty
```

#### `jj abandon`

Remove a revision, rebasing descendants onto its parent(s). Accepts revsets as positional args (default: `@`).

```sh
jj abandon                    # Abandon @
jj abandon REV                # Abandon specific revision
jj abandon REV1 REV2          # Abandon multiple
jj abandon --retain-bookmarks     # Move bookmarks to parent instead of deleting
jj abandon --restore-descendants  # Don't modify children's content
```

#### `jj duplicate`

Create copies of commits with new change IDs. Description is customizable via `templates.duplicate_description`.

```sh
jj duplicate REV               # Duplicate onto existing parents
jj duplicate -o DEST           # Duplicate onto DEST (alias: -d)
jj duplicate -A REV            # Duplicate, insert after REV
jj duplicate -B REV            # Duplicate, insert before REV
```

#### `jj restore`

Restore file contents from another revision. Without arguments, restores `@` from its parent(s) (similar to `jj abandon` but preserves description/metadata).

```sh
jj restore                          # Restore @ from parent (empty the commit)
jj restore --from REV PATH          # Restore PATH in @ from REV
jj restore --from REV --to DEST     # Restore into DEST from REV
jj restore --from @- PATH           # Undo changes to PATH (restore from parent)
jj restore -c REV                   # Undo changes in REV (--changes-in)
jj restore --restore-descendants    # Preserve descendant content when restoring
```

#### `jj revert`

Apply the reverse of given revision(s). Requires explicit placement.

```sh
jj revert -r REV -o DEST            # Create reverse-diff on top of DEST
jj revert -r REV -A AFTER           # Insert reverse-diff after AFTER
jj revert -r REV -B BEFORE          # Insert reverse-diff before BEFORE
```

Note: `--onto` (`-o`) is aliased as `-d`/`--destination`. A placement option (`-o`, `-A`, or `-B`) is required.

#### `jj parallelize`

Make sequential commits into siblings (parallel).

```sh
jj parallelize A::B            # Make A..B into siblings
```

#### `jj simplify-parents`

Remove redundant parent edges.

```sh
jj simplify-parents -r REV
```

#### `jj fix`

Run code formatters/fixers on revision content. Since v0.41, supports formatting only changed line ranges via `fix.tools.<name>.line-range-args` and `run-tool-if-zero-line-ranges` configs. Pass `--all-lines` to force whole-file formatting when `line-range-args` is configured.

Since v0.46, `line-range-args` (an array of string template args, e.g. separate start and end args) replaces the single-string `line-range-arg`.

```sh
jj fix                        # Fix @ (requires tools.* config)
jj fix -r REV                 # Fix specific revision
jj fix -r REV1::REV2          # Fix range
jj fix --all-lines            # Force whole-file (when line-range-args is set, v0.41+)
```

#### `jj run` (v0.43+)

Run a command across a set of revisions. Each revision is checked out in an isolated working copy; the command runs; the revision is amended with the result. Descendants are rebased by default (unless `--restore-descendants` is given).

**Usage policy:** `jj run` executes an arbitrary command and rewrites history in bulk. Claude MUST obtain explicit user approval before running it (unlike `jj git push`, which is unconditionally prohibited). This applies to `--ignore-changes` too -- it does not rewrite commits, but it still runs an arbitrary command.

Since v0.44, revisions are processed oldest to newest, and each revision starts only after the previous one has started (guaranteed even with `-j` above 1).

Since v0.45, a nonzero exit stops the run: remaining revisions are not processed (pass `--ignore-errors` to continue).

Since v0.47, conflicts are materialized using `ui.conflict-marker-style` instead of always `snapshot`.

Environment variables set in each invocation: `JJ_CHANGE_ID`, `JJ_COMMIT_ID`, `JJ_WORKSPACE_ROOT`.

Use `--` to separate `jj run` flags from command args that start with `-`.

```sh
jj run 'cargo fmt' -r 'mine() & mutable()'       # Format across own commits
jj run -j 4 -- pre-commit run .github/pre-commit.yaml  # Parallel, with --
jj run 'make test' -r REVSET --restore-descendants     # Keep descendants' content
jj run 'make test' -r REVSET --ignore-changes          # Read-only check (v0.44+)
jj run 'sed -i ...' -r 'description("refactor")'       # Scripted rewrite
```

Options:
- `-r/--revision REVSETS` — revisions to run against
- `-j/--jobs N` — parallelism (default 1; overrides `run.jobs` config)
- `--root` — run from working-copy root instead of cwd subdirectory
- `--clean` — delete each working copy before running (no cached artifacts)
- `--restore-descendants` — preserve descendants' content when rebasing
- `--passthrough` — connect stdout/stderr to the terminal instead of capturing (v0.44+; forces one job)
- `--ignore-changes` — discard working-copy changes, rewriting nothing (v0.44+). The read-only form for tests/linters; the only form that allows immutable commits without `--ignore-immutable`
- `--ignore-errors` — keep going after a nonzero exit; failed revisions are skipped, successful ones still applied atomically (v0.44+)
- `--keep-changes` — keep changes a command made even if it fails, e.g. fixers like `pre-commit` or `prek` that exit nonzero after rewriting files (v0.48+)
- `--sparse-patterns copy|full|empty` — sparse patterns for each working copy (v0.46+; default `copy` from the invoking workspace)

#### `jj metaedit`

Modify commit metadata without changing content. Accepts revsets as positional args (default: `@`).

```sh
jj metaedit -m "new message"             # Change description (without editor)
jj metaedit --update-author              # Update author name/email to current user
jj metaedit --update-author-timestamp    # Update author timestamp to now
jj metaedit --update-change-id           # Generate new change ID
jj metaedit --author "Name <email>"      # Set specific author
jj metaedit --author-timestamp "date"    # Set specific author date (RFC2822 or RFC3339)
jj metaedit --force-rewrite              # Rewrite even if no metadata changed (updates committer)
```

### Bookmarks (Branches)

#### `jj bookmark` (alias: `jj b`)

```sh
jj b create NAME               # Create bookmark at @ (alias: jj b c)
jj b create NAME -r REV        # Create at specific revision
jj b delete NAME               # Delete bookmark (alias: jj b d)
jj b move NAME                 # Move to @ (alias: jj b m)
jj b move NAME --to REV        # Move to specific revision (alias: -t)
jj b set NAME                  # Create or update (alias: jj b s)
jj b rename OLD NEW            # Rename (alias: jj b r)
jj b list                     # List local bookmarks (alias: jj b l)
jj b list --all               # Include remote bookmarks
jj b list --tracked           # Only tracked remote bookmarks
jj b advance                  # Advance closest bookmarks to @ (alias: jj b a)
jj b advance --to REV        # Advance closest bookmarks to REV
jj b advance NAME            # Advance specific bookmark to @
jj b track NAME                    # Start tracking remote bookmark (all remotes)
jj b track NAME --remote REMOTE   # Start tracking on specific remote
jj b untrack NAME                  # Stop tracking remote bookmark (all remotes)
jj b untrack NAME --remote REMOTE  # Stop tracking on specific remote
jj b forget NAME               # Forget without marking as deleted on remote (alias: jj b f)
```

Since v0.48, `jj b set` and `jj b move` move a bookmark backwards or sideways with a warning instead of failing. `--allow-backwards` is deprecated and does nothing.

Bookmark indicators in `jj log`:
- `main` = bookmark at this commit
- `main*` = local bookmark differs from remote (needs push or fetch)
- `main??` = conflicted bookmark

### Git Integration

#### `jj git clone`

```sh
jj git clone URL                    # Clone (colocated by default)
jj git clone URL DIR                # Clone into specific directory
jj git clone --no-colocate URL      # Non-colocated (Git data inside .jj/)
jj git clone -t 'v*' URL            # Fetch only matching tags (v0.44+)
jj git clone --object-hash sha256 URL  # SHA-256 Git repo (v0.44+)
```

Since v0.48, `jj git clone` uses the remote's object format (SHA-1 or SHA-256) unless `--object-hash` is given. An empty remote still falls back to `git.object-hash`. Trailing slashes are stripped before the `.git` suffix, so `.../repo.git/` clones into `repo`.

`--fetch-tags=all|none|included` was removed in v0.44. Use `-t/--tag PATTERN` instead.

#### `jj git init`

```sh
jj git init                         # Init new repo (colocated by default)
jj git init --colocate              # Explicitly colocated (same as default)
jj git init --no-colocate           # Non-colocated (Git data inside .jj/)
jj git init --git-repo PATH         # Wrap existing Git repo
jj git init --object-hash sha256    # SHA-256 Git repo (v0.44+; default sha1)
```

The object hash cannot be changed after init, and not all forges support SHA-256. The default comes from `git.object-hash`.

#### `jj git fetch`

```sh
jj git fetch                        # Fetch from default remote (bookmarks and tags)
jj git fetch --remote REMOTE        # Fetch from specific remote
jj git fetch --all-remotes          # Fetch from all remotes
jj git fetch -b 'main'              # Fetch only specific branch
jj git fetch -t 'v*'                # Fetch only matching tags (v0.44+)
jj git fetch --tracked              # Fetch only tracked bookmarks and tags
```

Since v0.44, tags are fetched like bookmarks: as `<name>@<remote>`, automatically tracked by a local tag of the same name. The first fetch in an existing repo re-fetches every tag to initialize tracking state. Git's `tagOpt` is ignored -- opt out with `remotes.<name>.fetch-tags = '~*'`.

#### `jj git push` (Claude MUST NOT run -- user only)

```sh
jj git push                          # Push tracking bookmarks/tags in remote_bookmarks()..@
jj git push -b NAME                   # Push specific bookmark
jj git push -t 'v*'                   # Push specific tag(s) (v0.44+)
jj git push -c @                      # Push current change (auto-creates bookmark)
jj git push --named feat=@            # Push @ under bookmark name "feat"
jj git push -r REVSET                 # Push bookmarks/tags pointing to these commits
jj git push --all                     # Push all bookmarks AND tags (including new)
jj git push --tracked                 # Push all tracked bookmarks and tags
jj git push --deleted                 # Push bookmark/tag deletions
jj git push --dry-run                 # Preview what would be pushed
jj git push --allow-empty-description # Allow pushing commits with empty descriptions
jj git push --allow-private           # Allow pushing private commits (see git.private-commits)
jj git push --allow-conflicts         # Allow pushing commits containing conflicts (v0.44+)
jj git push --remote a --remote b     # Push to several remotes at once (v0.46+; accepts string patterns)
```

Push safety: jj always verifies the remote matches its last-known state (like `git push --force-with-lease`).

Since v0.46, `git.push` may be a string pattern or an array of patterns selecting multiple default remotes, and `revsets.git-push` sets the default target revisions.

Since v0.44, tags are pushed alongside bookmarks: tracked tags push by default, and `--all`/`--tracked`/`--deleted` cover both. Only tracked tags can be deleted on the remote.

Since v0.48, `jj git push` also checks commits in `immutable()` for empty descriptions, missing author/committer, conflicts, and `git.private-commits`. Commits already on the target remote are still not checked. `git.confirm-before-push` makes it ask for confirmation before pushing.

Since v0.41, `jj git push --all`/`--tracked`/`-r REVSETS` no longer aborts when a bookmark is private or points to a conflicted commit -- ineligible bookmarks are silently skipped. Inspect output to confirm what was actually pushed.

#### `jj git remote`

```sh
jj git remote add NAME URL
jj git remote remove NAME
jj git remote rename OLD NEW
jj git remote list
```

#### `jj git import` / `jj git export`

Sync jj's view with the underlying Git repo. Since v0.44 both are disabled by default in colocated workspaces (where the sync happens automatically anyway) because they carried a race condition; they print `No import/export needed in colocated workspaces.` and exit 0.

```sh
jj git import                             # Import Git changes (non-colocated repos)
jj git export                             # Export jj changes to Git refs
jj git import --ignore-working-copy       # Force import past the colocated no-op
jj git export --ignore-working-copy       # Force export past the colocated no-op
```

Since v0.45, `jj git import` in non-colocated repos no longer imports commits from a detached Git HEAD.

Since v0.47, in non-colocated workspaces:
- `jj git fetch`/`push` no longer update remote-tracking Git refs; run `jj git export` to write remote bookmarks to Git.
- `jj git import; jj undo; jj git import` no longer re-imports external changes; run `jj git export` to reflect the undo in Git. `jj git fetch; jj undo; jj git fetch` still works.

#### `jj git colocation`

```sh
jj git colocation status      # Report colocation state of the current workspace
jj git colocation enable      # Colocate (moves the Git repo from inside .jj/ to the workspace root)
jj git colocation disable     # Undo colocation
```

Since v0.46 these work in non-default workspaces too: `enable` creates a Git worktree for the workspace and `disable` removes it.

### Conflict Resolution

#### `jj resolve`

```sh
jj resolve                     # Opens external merge tool (Claude cannot use)
jj resolve -r REV              # Opens external merge tool (Claude cannot use)
jj resolve -l                  # List conflicted files (safe -- no editor)
jj resolve PATH                # Opens external merge tool (Claude cannot use)
jj resolve --tool :ours        # Accept "ours" side (non-interactive, Claude can use)
jj resolve --tool :theirs      # Accept "theirs" side (non-interactive, Claude can use)
jj resolve --tool :editor      # Opens $EDITOR on the conflict markers; handles >2 sides (v0.47+, Claude cannot use)
```

Conflict resolution workflow:
```sh
jj new CONFLICTED_REV          # Create change on top of conflict
# ... edit files to resolve ...
jj squash                      # Squash resolution into conflicted commit
```

### Operations (Undo/Redo)

#### `jj undo`

```sh
jj undo                       # Undo last operation
# Can be repeated to go further back
jj undo --allow-cross-workspace  # Undo an operation made in another workspace (v0.46+)
```

Since v0.46, `jj undo` refuses when the last operation was performed in another workspace (`Error: Refusing to undo operation ... because it was performed in workspace NAME`). Prefer `jj op revert OP_ID` for a specific operation.

#### `jj redo`

```sh
jj redo                       # Redo last undone operation
jj redo --allow-cross-workspace  # Redo an undo made in another workspace (v0.46+)
```

#### `jj operation` (alias: `jj op`)

```sh
jj op log                     # Show operation history
jj op show OP_ID              # Show details of an operation (default: @)
jj op show -p                 # Show with patches
jj op diff --op OP_ID         # Show what changed in an operation
jj op diff --from OP1 --to OP2  # Compare two operations
jj op restore OP_ID           # Restore repo to state at operation
jj op revert OP_ID            # Create operation that reverses a specific operation
jj op abandon ..OP_ID         # Discard old operation history
jj op integrate OP_ID         # Make an operation part of the op log (v0.43+; pairs with --no-integrate-operation)
```

### File Operations

#### `jj file`

```sh
jj file list                  # List all tracked files
jj file list -r REV           # List files in specific revision
jj file show PATH             # Show file content
jj file show PATH -r REV      # Show file at specific revision
jj file annotate PATH         # Blame/annotate (like git blame), supports -T TEMPLATE
jj file search -p PATTERN     # Search file contents (regex by default since v0.41)
jj file search -p PATTERN --name-only  # Only paths of matching files (v0.44+)
jj file search -p PATTERN -n  # Prefix each match with its line number (v0.44+)
jj file search -p 'glob:*foo*'   # Use glob via kind:pattern syntax (v0.41+)
jj file search -p 'substring:foo' # Substring match via kind:pattern syntax (v0.41+)
jj file search -p PATTERN --skip-binary     # Skip binary files (v0.47+)
jj file search -p PATTERN --binary-as-text  # Match and print raw bytes of binary files (v0.47+)
jj file track PATH            # Start tracking a file
jj file untrack PATH          # Stop tracking a file
jj file chmod x PATH          # Set executable bit
jj file chmod n PATH          # Remove executable bit
jj file delete FILESET -r REV # Delete files from REV, rebasing descendants (v0.46+)
jj file edit PATH -r REV      # Opens $EDITOR on PATH in REV (v0.46+, Claude cannot use)
```

`jj file delete` and `jj file edit` rewrite REV (default `@`) and rebase its descendants; a non-`@` REV needs no checkout; pass `--restore-descendants` to keep descendants' content unchanged. `jj file edit` creates the file if absent and materializes conflict markers if conflicted.

Since v0.44, `jj file search` prints every matched line prefixed by its path (it previously printed only the paths of matching files). Use `--name-only` for the old behavior. Since v0.47, a file with a null byte in its first 8000 bytes is treated as binary and reported as `Binary file matches: <path>`.

### Workspaces

Workspaces are multiple working copies attached to the same repo (analogous to `git worktree`). Each workspace has its own working-copy commit (`@`) and its own sparse patterns, but they all share the same repository data, bookmarks, and operation log.

A common use case is running a build or test in one workspace while continuing to edit code in another. Unlike `git worktree`, workspaces share the full mutable history -- a rebase in one workspace is immediately visible in all others.

```sh
jj workspace add PATH                  # Create workspace at PATH
jj workspace add PATH --name NAME      # Create with explicit name (default: dir basename)
jj workspace add PATH -r @-            # Old (pre-v0.48) default: on top of @'s parent
jj workspace add PATH -r REV           # Create with working copy on top of REV
jj workspace add PATH -r REV1 -r REV2  # Create with merge working copy
jj workspace add PATH --sparse-patterns=empty  # Create with empty sparse checkout
jj workspace add PATH --colocate       # Also create a Git worktree (v0.46+)
jj workspace add PATH --no-colocate    # Never create a Git worktree (v0.46+)
jj workspace list                      # List all workspaces (shows roots since v0.44)
jj workspace rename NEW_NAME           # Rename current workspace
jj workspace forget [NAME]             # Stop tracking workspace (doesn't delete files)
jj workspace remove NAME               # Snapshot, then DELETE the workspace directory (v0.46+)
jj workspace root                      # Show workspace root (also: jj root)
jj workspace update-stale              # Update after concurrent operations from another workspace
```

Key behaviors:
- Each workspace appears in `jj log` as `<workspace_name>@` (e.g., `build@`)
- The default workspace (from `jj git clone` or `jj git init`) is named `default`
- `@` always refers to the current workspace's working-copy commit; use `<name>@` to refer to another workspace's working copy
- Workspaces can become **stale** when another workspace modifies shared state; run `jj workspace update-stale` to sync
- `jj workspace forget` leaves the directory on disk (since v0.46 it removes the matching Git worktree, if any); `jj workspace remove` deletes the directory and cannot remove the default workspace. Claude MUST confirm with the user before `remove` -- it destroys untracked and ignored files in that directory
- Each workspace inherits sparse patterns from the creating workspace by default (override with `--sparse-patterns`)
- The `working_copies()` revset matches all workspace working-copy commits
- Since v0.44, `jj workspace list` prints each workspace's root path; customize with `-T` or `templates.workspace_list`. The root is optional (`Option<FsPath>`) -- workspaces created before jj 0.38.0 recorded none, and a recorded path goes stale if the directory moves
- Since v0.46, `jj workspace list`/`root` show every recorded path, including unreachable ones (`root` warns)
- Since v0.47, `jj workspace remove` also removes stale workspaces, and `jj workspace add` attributes its operations to the invoking workspace, so `jj undo` there works
- Since v0.48, `jj workspace add` without `-r` creates the new working-copy commit on the closest immutable ancestor, `heads(::@ & immutable())`, instead of on `@`'s parents. Mutable work in the current stack is not in the new workspace. Override the default with `revsets.workspace-add` (e.g. `"@-"`). It also fails when the current workspace has no working copy; a fallback such as `coalesce(heads(::present(@) & immutable()), trunk())` tolerates that
- Since v0.46, non-default workspaces can be colocated through Git worktrees. `jj workspace add` colocates by default when the current workspace is colocated and `git.colocate` is `true`. Requires `git` 2.42.0+ (`git worktree add --orphan`)

### Tags

Tags mirror bookmarks since v0.44: they are fetched as `<name>@<remote>`, tracked or untracked individually, and tracked tags are pushed by default.

```sh
jj tag list                   # List tags (alias: jj tag l)
jj tag list -a                # Include all tracked and untracked remote tags (v0.44+)
jj tag list --remote REMOTE   # Remote tags from a specific remote (v0.44+)
jj tag list -t                # Tracked remote tags only (v0.44+)
jj tag list -c                # Conflicted tags only (v0.44+)
jj tag list -r REVSET         # Tags whose local targets are in REVSET
jj tag set NAME               # Create/update tag at @ (alias: jj tag s)
jj tag set NAME -r REV        # Create/update tag at REV
jj tag set NAME --allow-move  # Permit moving an existing tag
jj tag delete NAME            # Delete tag (alias: jj tag d)
jj tag track NAME@REMOTE      # Start tracking a remote tag (v0.44+)
jj tag untrack NAME@REMOTE    # Stop tracking a remote tag (v0.44+)
jj tag track 'v*' --remote origin   # Track by pattern on a remote (v0.44+)
```

Fetched tags are tracked by default, so `jj tag track` is mainly for tags that were untracked explicitly. An untracked remote tag is only a pointer to the last fetch -- it is not imported as a local tag.

### Sparse Checkouts

Control which files are present in the working copy.

```sh
jj sparse list                # List current sparse patterns
jj sparse set --add PATH      # Add path to sparse checkout
jj sparse set --remove PATH   # Remove path from sparse checkout
jj sparse reset               # Reset to full checkout
jj sparse edit                # Opens $EDITOR (Claude cannot use)
```

### Arrange (TUI -- user only)

Interactively rearrange the commit graph in a TUI editor. Claude cannot use this command.

```sh
jj arrange                         # Arrange mutable commits reachable from @
jj arrange -r REVSET               # Arrange specific revisions
```

### Bisect

```sh
jj bisect run --range GOOD..BAD CMD        # Run CMD to find first bad revision
jj bisect run --range GOOD..BAD --find-good CMD  # Find first good revision instead
jj bisect run --range v1.0..main -- bash -c "cargo test"  # Use -- for args with dashes
jj bisect run --range GOOD..BAD --trust-endpoints CMD     # Skip pre-bisection checks (v0.46+)
```

The target commit ID is available in `$JJ_BISECT_TARGET`. Exit codes: 0 = good, 125 = skip, 127 = abort, other = bad.

Since v0.46, `jj bisect run` first runs CMD on the endpoints it assumes good and bad, to confirm the range actually goes from good to bad. Since v0.45 it reports when skipped revisions make the first bad revision ambiguous.

### Configuration

```sh
jj config list                # List all config
jj config get KEY             # Get specific config value
jj config set --user KEY VAL  # Set user-level config
jj config set --repo KEY VAL  # Set repo-level config
jj config set --file PATH KEY VAL  # Set in a specific loaded config file (v0.45+)
jj config unset --file PATH KEY    # Unset in a specific loaded config file (v0.45+)
jj config edit --user         # Opens $EDITOR (Claude cannot use)
jj config edit --repo         # Opens $EDITOR (Claude cannot use)
jj config path --user         # Show user config file path
jj config path --repo         # Show repo config file path
jj config gc                  # Find and optionally delete repo/workspace configs whose paths no longer exist (workspaces since v0.47)
```

Since v0.45, `--user` targets the first loaded user config file (e.g. `~/.config/jj/config.toml` or the first file in `conf.d/`) instead of prompting. Use `--file PATH` to target another one; PATH must be a recognized config location (user config, `conf.d/*.toml`, repo/workspace config, or a file loaded with `--config-file`), otherwise jj errors with `is not a valid jj configuration file location`.

Key config settings:
```toml
[user]
name = "Your Name"
email = "you@example.com"

[ui]
diff-editor = ":builtin"      # Or "meld", "vimdiff", etc.
merge-editor = "meld"         # External merge tool
default-command = "log"        # Command when running bare `jj`
pager = "less -FRX"            # Built-in default adds -K since v0.45 (Ctrl+C exits cleanly)
editor = ["emacs", "+$line", "$path"]  # $path/$line substitution (v0.46+)

[git]
push = "origin"                # Default push remote(s); pattern or array of patterns (v0.46+)
private-commits = "none()"    # Commits not allowed to push (default: none())
object-hash = "sha1"           # Hash for newly initialized Git repos (v0.44+; or "sha256")
colocate = true                # Default colocation for new repos; since v0.46 also new workspaces (Git worktrees)

[aliases]
# <name>.enabled = false disables a built-in or earlier-layer alias (v0.46+)

[diff.stat]
max-bar-width = 10             # Cap the ++-- bar width in --stat output (v0.44+)

# git.auto-local-bookmark was removed in v0.42. Use per-remote tracking config instead:
[remotes.origin]
auto-track-bookmarks = "glob:*"  # Track all bookmarks from 'origin' automatically
fetch-tags = "v*"                # Tags to fetch by default (v0.44+; '~*' disables)

[revset-aliases]
'trunk()' = 'main@origin'     # Override trunk detection
```

Note: the published `config-schema.json` calls the diff-stat key `diff.stat.context`, but the implementation reads `diff.stat.max-bar-width`. Use `max-bar-width`.

#### Template Customization

Users can override the default output format of most commands via `[templates]` config. This changes what `jj log`, `jj show`, `jj op log`, etc. print.

```toml
[templates]
log = '<template string>'                  # jj log output per revision
show = '<template string>'                 # jj show output
log_node = '<template string>'             # Graph node symbol (default: ○/◆/@)
op_log = '<template string>'               # jj op log output per operation
op_log_node = '<template string>'          # Op graph node symbol
file_annotate = '<template string>'        # jj file annotate output per line
git_push_bookmark = '<template string>'    # Auto bookmark name for jj git push -c
revert_description = '<template string>'   # Description for jj revert commits
duplicate_description = '<template string>' # Description for jj duplicate commits
workspace_list = '<template string>'       # jj workspace list output (v0.44+)
```

The template language uses keywords like `change_id`, `commit_id`, `description`, `author`, `bookmarks`, `tags`, `working_copies`, `empty`, `conflict`, `timestamp`, etc. Methods can be chained: `change_id.shortest(8)`, `description.first_line()`, `author.name()`.

v0.44 template additions:
- `try(expr, fallback...)` returns the first expression that evaluates without a runtime error. Parse and type errors still propagate.
- `FsPath` is a new type with `.absolute()` and `.relative()`. `RepoPath.absolute()` returns `FsPath` (was `String`), and `WorkspaceRef.root()` plus `jj config list`'s `path` keyword return `Option<FsPath>`.
- `diff.stat()` takes an optional second argument `max_bar_width` limiting the `++--` bar.

v0.46 template changes:
- `List.get()`, `.first()` and `.last()` return `Option<T>` instead of erroring when out of bounds, so they can be tested with `if()`.
- `json()` accepts map literals: `json({'key' => value})`.
- `fill()` takes a named `break_words` parameter to break words longer than the width.
- `TreeEntry.normal_value()` returns a `TreeValue` with the full object ID (including Git submodule commit IDs).

v0.47 template changes:
- Top-level `revset(revset: Stringify) -> List<Commit>` evaluates a revset; `Commit.contained_in()` accepts a `Stringify` (was `StringLiteral`), so both take computed strings.
- `Timestamp.format()` follows [jiff's strftime syntax](https://docs.rs/jiff/latest/jiff/fmt/strtime/index.html) instead of chrono's. `%v` and `%+` are gone (use `%e-%b-%Y`, `%Y-%m-%dT%H:%M:%S%.3f%:z`); `%Z` prints an abbreviation (use `%:z` for an offset); `%f` prints only needed digits (use `%9f` or `%N` for 9) and `%.f` no longer pads to 3, 6 or 9 digits; `%:::z` includes non-zero offset minutes; `%c`, `%x`, `%r` output changed.
- `json(timestamp)` prints a UTC offset as `+00:00` instead of `Z`.
- `.removed_targets()` and `.added_targets()` on bookmarks/tags return `List<Option<Commit>>`; conflicted bookmark/tag lists include absent targets.
- `TreeEntry.removed_values()`/`.added_values()` return `List<Option<TreeValue>>`; `TreeValue` gained `.object_id()`, `.file_type()`, `.executable()`.
- `WorkspaceRef.current_workspace() -> Boolean` identifies the current workspace (differs from `self.target().current_working_copy()` when several workspaces share a commit).

v0.48 template changes:
- `with(values..., |names...| body)` binds expressions to names inside a lambda. Each use re-evaluates the expression (like a temporary template alias; no performance gain).
- `if(condition, then, else)` and `try()` keep the branch type when all branches match, so `if(x, 1, 2) + 3` works.
- `AnnotationLine.hunk_index()` for `jj file annotate` templates.
- `json()` with `ui.log-word-wrap = true` warns that wrapping can break the JSON. Pass `--config ui.log-word-wrap=false` when parsing JSON output.
- Graph lines in `jj log`, `jj evolog`, `jj op log`, `jj op show` and `jj op diff` carry the labels `graph line0` to `graph line11` (no color by default; set them in `[colors]`). Node symbols also get the `graph` and line labels.

An `Option` unwraps implicitly when a method is called on it, so `self.root().relative()` reads fine when a root exists. When it is absent the template does not abort -- it renders `<Error: No FsPath available>` inline for that row. Guard with `if()` or `try()` to substitute your own placeholder:

```sh
# Bookmark name, falling back to the change ID
jj log -T 'try(bookmarks.first().name(), change_id.shortest(8)) ++ "\n"'

# Workspace roots -- root() is optional, so supply a placeholder
jj workspace list -T 'self.name() ++ " " ++ if(self.root(), self.root().relative(), "<none>") ++ "\n"'

# Same idea via try(), useful where the value is usually absent
jj config list -T 'name ++ "=" ++ try(path.relative(), "<none>") ++ "\n"'
```

Example custom log template:
```toml
[templates]
log = '''
separate(" ",
  change_id.shortest(),
  bookmarks,
  description.first_line(),
) ++ "\n"
'''
```

Other output-affecting config:
```toml
[revsets]
# Default for jj log since v0.44. Build on it rather than copying its
# expansion -- e.g. log = "builtin_log() | mine()"
log = "builtin_log()"
converge = "mutable() & divergent()"  # Default search space for jj converge (v0.45+)
# git-push = "REVSET"                 # Default targets for jj git push (v0.46+)
git-sign-on-push = "none()"           # Commits signed by jj git push and, since v0.48, jj gerrit upload (v0.47.1+; replaces deprecated git.sign-on-push)
# workspace-add = "@-"                # Default parents for jj workspace add (v0.48+; default heads(::@ & immutable()))

[revset-aliases]
'trunk()' = 'main@origin'            # What trunk() resolves to
'immutable_heads()' = 'trunk() | tags()'  # What is considered immutable (default also includes untracked_remote_tags() since v0.45)

[ui]
default-command = "log"               # What bare `jj` runs (default: log)
```

**When programmatically reading jj output**, use `-T` to force a known template rather than relying on the user's configured format:
```sh
# Get just the change ID of @
jj log --no-graph -r @ -T 'change_id.shortest() ++ "\n"'

# Get commit ID
jj log --no-graph -r @ -T 'commit_id ++ "\n"'

# Get bookmark names at a revision
jj log --no-graph -r @ -T 'bookmarks.join(",") ++ "\n"'

# Get description of a revision (via jj show)
jj show -r REV --no-patch -T 'description'
```

**If output looks unexpected**, check for custom config:
```sh
jj config list templates       # Active template overrides
jj config list revsets         # Active revset overrides (including revsets.log)
jj config list revset-aliases  # Custom revset aliases (trunk(), etc.)
```

### Gerrit Integration

```sh
jj gerrit upload               # Upload changes to Gerrit for code review
jj gerrit upload -r REV        # Upload specific revision
jj gerrit upload -m "msg"      # With message (v0.41+)
jj gerrit upload --edit        # Edit the change set on Gerrit (v0.41+)
jj gerrit upload --merged      # Mark as merged (v0.41+)
jj gerrit upload --hashtag a --hashtag b  # Multiple hashtags (v0.41+)
```

Since v0.48, `jj gerrit upload` uploads the ancestors of the given revisions that are not on the remote (previously: their mutable ancestors). It fails if any of them are immutable, because adding the `Change-Id` trailer rewrites them. Revisions already on the remote are no longer rejected. Final upload commits are signed per `revsets.git-sign-on-push`, again on each attempt.

### Signing

```sh
jj sign -r REV                # Sign a revision
jj unsign -r REV              # Remove signature
```

Since v0.47.1, `revsets.git-sign-on-push` (default `none()`) selects commits `jj git push` signs; the boolean `git.sign-on-push` is deprecated and `true` migrates to `"~signed() & mine()"`. Since v0.47, signing runs in a separate operation before the push, so commits stay signed if the push fails.

### Utilities

```sh
jj util diff PATH1 PATH2      # Diff two files on disk with jj's diff formats (v0.46+; --git, --color-words, --tool)
```

## Revset Reference

### Symbols

| Symbol            | Meaning                                       |
|-------------------|-----------------------------------------------|
| `@`               | Working-copy commit                           |
| `@-`              | Parent of `@`                                 |
| `<name>@<remote>` | Remote bookmark/tag (e.g., `main@origin`)     |
| `<change_id>/<n>` | Change offset (nth divergent commit, 0-based) |
| `root()`          | Virtual root commit (ancestor of all)         |

Symbol resolution priority: tag name > bookmark name > Git ref > commit/change ID. Use `commit_id()` to force ID interpretation.

### Operators (by binding strength, strongest first)

| Operator | Meaning                            |
|----------|------------------------------------|
| `x-`     | Parents of x                       |
| `x+`     | Children of x                      |
| `x::`    | Descendants of x (inclusive)       |
| `::x`    | Ancestors of x (inclusive)         |
| `x..`    | Not ancestors of x (`~::x`)        |
| `..x`    | Ancestors of x excluding root      |
| `x::y`   | Ancestry path from x to y          |
| `x..y`   | Ancestors of y, not ancestors of x |
| `~x`     | Complement                         |
| `x & y`  | Intersection                       |
| `x ~ y`  | Difference                         |
| `x \| y` | Union                              |

### Functions

| Function                                 | Description                                     |
|------------------------------------------|-------------------------------------------------|
| `parents(x, [depth])`                    | Parents, optionally at given depth              |
| `children(x, [depth])`                   | Children, optionally at given depth             |
| `ancestors(x, [depth])`                  | Ancestors (= `::x`) with optional depth limit   |
| `descendants(x, [depth])`                | Descendants (= `x::`) with optional depth limit |
| `connected(x)`                           | `x::x` -- all commits connecting members of x   |
| `reachable(srcs, domain)`                | Commits reachable from srcs via a path entirely inside domain |
| `heads(x)`                               | Commits in x with no descendants in x           |
| `roots(x)`                               | Commits in x with no ancestors in x             |
| `latest(x, [count])`                     | Latest count commits by timestamp               |
| `fork_point(x)`                          | Common ancestor(s) of all in x                  |
| `merge_point(x)`                         | Common descendant(s) of all in x (v0.44+)       |
| `builtin_log()`                          | The built-in default `jj log` revset (v0.44+)   |
| `bookmarks([pattern])`                   | Local bookmark targets                          |
| `remote_bookmarks([name], [remote=pat])` | Remote bookmark targets                         |
| `tracked_remote_bookmarks(...)`          | Tracked remote bookmarks                        |
| `tags([pattern])`                        | Tag targets                                     |
| `trunk()`                                | Main branch commit                              |
| `visible_heads()`                        | All visible heads                               |
| `mine()`                                 | Authored by current user                        |
| `author(pattern)`                        | Match author name or email                      |
| `author_name(pattern)`                   | Match author name                               |
| `author_email(pattern)`                  | Match author email                              |
| `committer(pattern)`                     | Match committer                                 |
| `description(pattern)`                   | Match description                               |
| `subject(pattern)`                       | Match first line of description                 |
| `author_date(pattern)`                   | Match author date                               |
| `committer_date(pattern)`                | Match committer date                            |
| `files(expression)`                      | Commits modifying matching files                |
| `diff_lines(text, [files])`              | Commits with matching diff lines                |
| `empty()`                                | Commits with no file changes                    |
| `conflicts()`                            | Commits with conflicts                          |
| `divergent()`                            | Divergent changes                               |
| `merges()`                               | Merge commits                                   |
| `signed()`                               | Signed commits                                  |
| `present(x)`                             | x, or `none()` if any commit doesn't exist      |
| `coalesce(revsets...)`                   | First non-empty revset                          |
| `working_copies()`                       | Working copies across all workspaces            |
| `mutable()`                              | Mutable commits                                 |
| `immutable()`                            | Immutable commits                               |
| `commit_id(prefix)`                      | Resolve as commit ID (overrides symbol priority)|
| `at_operation(op, x)`                    | Evaluate x at a previous operation              |

### String Patterns (used in functions)

| Pattern              | Meaning                     |
|----------------------|-----------------------------|
| `"string"` (default) | Glob match                  |
| `exact:"string"`     | Exact match                 |
| `glob:"pattern"`     | Glob with `*`, `?`, `[...]` |
| `regex:"pattern"`    | Regular expression          |
| `substring:"string"` | Substring match             |

Append `-i` for case-insensitive: `glob-i:"Fix*"`.

### Date Patterns

| Pattern         | Example                              |
|-----------------|--------------------------------------|
| `after:"date"`  | `author_date(after:"2024-01-01")`    |
| `before:"date"` | `committer_date(before:"yesterday")` |

Accepts: `2024-02-01`, `2024-02-01T12:00:00-08:00`, `2 days ago`, `yesterday 5pm`.

Since v0.47, local times on a daylight saving transition day use that time's UTC offset; before, the offset at the start of the day was used, so times after the transition were off by an hour.

## Fileset Reference

Filesets select sets of files within commands. Used as positional args to many commands.

| Pattern               | Meaning                                    |
|-----------------------|--------------------------------------------|
| `"path"` (default)    | `prefix-glob:` -- cwd-relative path prefix |
| `cwd:"path"`          | cwd-relative path prefix                   |
| `file:"path"`         | Exact file path (cwd-relative)             |
| `glob:"pattern"`      | Unix glob (cwd-relative)                   |
| `root:"path"`         | Workspace-relative path prefix             |
| `root-file:"path"`    | Workspace-relative exact path              |
| `root-glob:"pattern"` | Workspace-relative glob                    |

Operators: `~x` (not), `x & y` (and), `x ~ y` (difference), `x \| y` (or).

```sh
jj diff '~Cargo.lock'                    # Diff excluding Cargo.lock
jj file list 'src ~ glob:"**/*.rs"'      # Files in src, excluding .rs
jj split -m "msg" '~tests'               # Split: tests go to second commit
```

## Global Options

| Option                             | Description                         |
|------------------------------------|-------------------------------------|
| `-R PATH`                          | Use repo at PATH                    |
| `--ignore-working-copy`            | Don't snapshot/update working copy  |
| `--ignore-immutable`               | Allow rewriting immutable commits   |
| `--at-operation OP` / `--at-op OP` | Load repo at specific operation     |
| `--no-integrate-operation`         | Skip op-log integration and working-copy update (v0.41+) |
| `--color always\|never\|auto`      | Color output                        |
| `--quiet`                          | Suppress non-primary output         |
| `--no-pager`                       | Disable pager                       |
| `--config KEY=VAL`                 | Override config (repeatable)        |
| `--config-file PATH`               | Additional config file (repeatable) |

Since v0.48, in colocated workspaces, `--ignore-working-copy` and `--at-op` also stop jj from exporting to Git `HEAD` and refs.

Since v0.44, repeating a single-value argument is no longer an error -- the last occurrence wins. `jj log -n 5 -n 10` shows 10, so an argument baked into an alias or wrapper can be overridden on the command line. Genuinely repeatable arguments (`--config`, `jj log -r`) still collect every value.
