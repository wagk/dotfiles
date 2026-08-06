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
- **Immutable**: Commits that jj prevents rewriting (trunk, tags, untracked remote bookmarks)
- **Colocated**: Repo where `.jj/` and `.git/` coexist (both jj and git commands work)
- **Divergent change**: A change ID pointing to multiple visible commits (usually a mistake)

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
jj describe                   # Opens $EDITOR (Claude: always use -m instead)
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
jj split PATH                  # Put PATH in first commit, rest in second (non-interactive)
jj split -r REV                # Split a different revision (opens diff editor without PATH)
jj split -p                    # Split into parallel siblings instead of parent-child
```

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

Run code formatters/fixers on revision content. Since v0.41, supports formatting only changed line ranges via `fix.tools.<name>.line-range-arg` and `run-tool-if-zero-line-ranges` configs. Pass `--all-lines` to force whole-file formatting when `line-range-arg` is configured.

```sh
jj fix                        # Fix @ (requires tools.* config)
jj fix -r REV                 # Fix specific revision
jj fix -r REV1::REV2          # Fix range
jj fix --all-lines            # Force whole-file (when line-range-arg is set, v0.41+)
```

#### `jj run` (v0.43+)

Run a command across a set of revisions. Each revision is checked out in an isolated working copy; the command runs; the revision is amended with the result. Descendants are rebased by default (unless `--restore-descendants` is given).

**Usage policy:** `jj run` executes an arbitrary command and rewrites history in bulk. Claude must obtain explicit user approval before running it (unlike `jj git push` which is unconditionally forbidden, this command requires confirmation first). This applies to `--ignore-changes` too -- it does not rewrite commits, but it still runs an arbitrary command.

Since v0.44, revisions are processed oldest to newest, and each revision starts only after the previous one has started (guaranteed even with `-j` above 1).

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
jj git clone --object-hash sha256 URL  # SHA-256 Git repo (v0.44+; default sha1)
```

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

#### `jj git push` (FORBIDDEN for Claude -- user only)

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
```

Push safety: jj always verifies the remote matches its last-known state (like `git push --force-with-lease`).

Since v0.44, tags are pushed alongside bookmarks: tracked tags push by default, and `--all`/`--tracked`/`--deleted` cover both. Only tracked tags can be deleted on the remote.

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

### Conflict Resolution

#### `jj resolve`

```sh
jj resolve                     # Opens external merge tool (Claude cannot use)
jj resolve -r REV              # Opens external merge tool (Claude cannot use)
jj resolve -l                  # List conflicted files (safe -- no editor)
jj resolve PATH                # Opens external merge tool (Claude cannot use)
jj resolve --tool :ours        # Accept "ours" side (non-interactive, Claude can use)
jj resolve --tool :theirs      # Accept "theirs" side (non-interactive, Claude can use)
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
```

#### `jj redo`

```sh
jj redo                       # Redo last undone operation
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
jj file track PATH            # Start tracking a file
jj file untrack PATH          # Stop tracking a file
jj file chmod x PATH          # Set executable bit
jj file chmod n PATH          # Remove executable bit
```

Since v0.44, `jj file search` prints every matched line prefixed by its path (it previously printed only the paths of matching files). Use `--name-only` for the old behavior.

### Workspaces

Workspaces are multiple working copies attached to the same repo (analogous to `git worktree`). Each workspace has its own working-copy commit (`@`) and its own sparse patterns, but they all share the same repository data, bookmarks, and operation log.

A common use case is running a build or test in one workspace while continuing to edit code in another. Unlike `git worktree`, workspaces share the full mutable history -- a rebase in one workspace is immediately visible in all others.

```sh
jj workspace add PATH                  # Create workspace at PATH
jj workspace add PATH --name NAME      # Create with explicit name (default: dir basename)
jj workspace add PATH -r REV           # Create with working copy on top of REV
jj workspace add PATH -r REV1 -r REV2  # Create with merge working copy
jj workspace add PATH --sparse-patterns=empty  # Create with empty sparse checkout
jj workspace list                      # List all workspaces (shows roots since v0.44)
jj workspace rename NEW_NAME           # Rename current workspace
jj workspace forget [NAME]             # Stop tracking workspace (doesn't delete files)
jj workspace root                      # Show workspace root (also: jj root)
jj workspace update-stale              # Update after concurrent operations from another workspace
```

Key behaviors:
- Each workspace appears in `jj log` as `<workspace_name>@` (e.g., `build@`)
- The default workspace (from `jj git clone` or `jj git init`) is named `default`
- `@` always refers to the current workspace's working-copy commit; use `<name>@` to refer to another workspace's working copy
- Workspaces can become **stale** when another workspace modifies shared state; run `jj workspace update-stale` to sync
- `jj workspace forget` only removes tracking -- delete the directory yourself
- Each workspace inherits sparse patterns from the creating workspace by default (override with `--sparse-patterns`)
- The `working_copies()` revset matches all workspace working-copy commits
- Since v0.44, `jj workspace list` prints each workspace's root path; customize with `-T` or `templates.workspace_list`. The root is optional (`Option<FsPath>`) -- workspaces created before jj 0.38.0 recorded none, and a recorded path goes stale if the directory moves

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
```

The target commit ID is available in `$JJ_BISECT_TARGET`. Exit codes: 0 = good, 125 = skip, 127 = abort, other = bad.

### Configuration

```sh
jj config list                # List all config
jj config get KEY             # Get specific config value
jj config set --user KEY VAL  # Set user-level config
jj config set --repo KEY VAL  # Set repo-level config
jj config edit --user         # Opens $EDITOR (Claude cannot use)
jj config edit --repo         # Opens $EDITOR (Claude cannot use)
jj config path --user         # Show user config file path
jj config path --repo         # Show repo config file path
```

Key config settings:
```toml
[user]
name = "Your Name"
email = "you@example.com"

[ui]
diff-editor = ":builtin"      # Or "meld", "vimdiff", etc.
merge-editor = "meld"         # External merge tool
default-command = "log"        # Command when running bare `jj`
pager = "less -FRX"

[git]
push = "origin"                # Default push remote
private-commits = "none()"    # Commits not allowed to push (default: none())
object-hash = "sha1"           # Hash for newly initialized Git repos (v0.44+; or "sha256")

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

[revset-aliases]
'trunk()' = 'main@origin'            # What trunk() resolves to
'immutable_heads()' = 'trunk() | tags()'  # What is considered immutable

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

### Signing

```sh
jj sign -r REV                # Sign a revision
jj unsign -r REV              # Remove signature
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
jj split '~tests'                        # Split: tests go to second commit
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

Since v0.44, repeating a single-value argument is no longer an error -- the last occurrence wins. `jj log -n 5 -n 10` shows 10, so an argument baked into an alias or wrapper can be overridden on the command line. Genuinely repeatable arguments (`--config`, `jj log -r`) still collect every value.
