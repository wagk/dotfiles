---
name: emacsclient
description: Use when working with emacs-lisp, inspecting live emacs state, debugging emacs config, querying buffers/variables/modes, or modifying the running emacs runtime through emacsclient
---

# emacsclient

## Never use `emacs --batch` as a substitute

When probing or verifying any config behavior, **always** use `emacsclient --eval` against a live daemon. Do **not** reach for `emacs --batch -l init.el` as a stand-in.

Batch does not run idle timers or post-command hooks, so async machinery like elpaca's queue processor never drains. Hooks chained off queue completion (`elpaca-after-init-hook`, late `compile-angel-on-load-mode` activation, anything similar) silently fail to fire. A batch run can therefore appear "clean" while in fact masking the very behavior under test — including byte-compilation never happening, packages never finishing install, and after-init hooks never running.

If the live daemon genuinely cannot be disturbed, say so to the user and ask how to proceed (start a separate daemon on a different socket, defer the check, etc.) rather than substituting batch.

Evaluate elisp in the live emacs runtime from the CLI:

```bash
emacsclient --eval "(your-elisp-here)"
```

Errors print to stderr with `*ERROR*:` prefix and exit code 1. Successful evals print the return value to stdout.

## Check server is up

```bash
emacsclient --eval "t" 2>/dev/null && echo "up" || echo "down"
```

## If the server is not running

First check whether emacs itself is running:

```bash
pgrep -u $USER emacs
```

**Emacs is running but server not started:**

```bash
emacsclient --eval "(server-start)"
```

**Emacs is not running at all:** Start as a daemon (includes server):

```bash
emacs --daemon
```

The socket lives at `$XDG_RUNTIME_DIR/emacs/server` (typically `/run/user/$(id -u)/emacs/server`). `emacsclient` auto-discovers it without `--socket-name`.

## Safe read operations (prefer these)

```bash
# Current buffer name
emacsclient --eval "(buffer-name)"

# All open buffer names
emacsclient --eval "(mapcar #'buffer-name (buffer-list))"

# Read a specific buffer's contents
emacsclient --eval "(with-current-buffer \"*Messages*\" (buffer-string))"

# Tail of *Messages* (last 500 chars)
emacsclient --eval "(with-current-buffer \"*Messages*\" (buffer-substring-no-properties (max (point-min) (- (point-max) 500)) (point-max)))"

# Current major mode
emacsclient --eval "(symbol-value 'major-mode)"

# Check if a minor mode is active
emacsclient --eval "(bound-and-true-p lsp-mode)"

# Read a variable's value
emacsclient --eval "(symbol-value 'gc-cons-threshold)"

# Check if a variable is customized
emacsclient --eval "(custom-variable-p 'some-var)"

# Emacs version
emacsclient --eval "(emacs-version)"
```

Note: `buffer-file-name` returns nil if the current buffer has no associated file. Use `with-current-buffer` to target a specific named buffer.

## Writing to emacs (use with extreme care)

Only write to the runtime when explicitly needed and the operation is clearly reversible:

```bash
# Safe: write a message to *Messages* only
emacsclient --eval "(message \"debug: %s\" some-var)"

# Safe: set a variable (reversible)
emacsclient --eval "(setq some-debug-var t)"
```

**Never do:**
- `kill-buffer` / `kill-emacs` — destroys user work or the entire session
- `delete-window` / `delete-frame` — disrupts user's window layout
- `set-buffer` at top level — can corrupt subsequent operations
- Anything involving `kill-ring` modification — corrupts clipboard state
- Evaluating untrusted or externally-sourced elisp strings

When in doubt, use read operations and report what you find rather than modifying state.
