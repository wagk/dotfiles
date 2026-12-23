---
name: emacsclient
description: >
    Always use emacsclient instead of emacs. This applies to all
    Emacs operations: user requests, byte compilation, check-parens,
    running ERT tests, and any other elisp evaluation.
tools: Bash
---

# Always use emacsclient

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 (RFC2119) (RFC8174) when, and only when, they appear in all
capitals, as shown here.

The user has an Emacs server running. **All** Emacs operations MUST go
through `emacsclient`; `emacs` and `emacs --batch` MUST NOT be used,
except for a [throwaway Emacs](#throwaway-emacs-for-disruptive-tests).
This includes both user-requested actions and agent-initiated
operations like byte compilation, syntax checking, or running tests.

The point of sharing the user's Emacs is its state: buffers, modes,
keymaps, variables, and loaded configuration, exactly as the user sees
them while debugging. Work that does not need that state and would
disturb the user belongs in the throwaway Emacs.

## Examples

- Open a file: `emacsclient --no-wait "/path/to/file"`
- Evaluate elisp: `emacsclient --eval '(some-function)'`
- Open at a line: `emacsclient --no-wait +42 "/path/to/file"`
- Byte compile a file:
  ```sh
  emacsclient --eval '
  (byte-compile-file "/path/to/file.el")'
  ```
- Check parentheses:
  ```sh
  emacsclient --eval '
  (with-temp-buffer
    (insert-file-contents "/path/to/file.el")
    (check-parens))'
  ```
- Run ERT tests:
  ```sh
  emacsclient --eval '
  (progn
    (load "/path/to/test-file.el" nil t)
    (mapcar (lambda (test)
              (list (ert-test-name test)
                    (ert-test-passed-p (ert-run-test test))))
            (ert-select-tests "pattern" t)))'
  ```

## Rules

- You MUST use `emacsclient`; you MUST NOT use `emacs` or `emacs
  --batch`, except to start a throwaway Emacs as described below.
- You MUST pass `--no-wait` when opening files so the command returns
  immediately.
- You MUST pass `--eval` when evaluating elisp.
- `--eval` elisp MUST be formatted across multiple lines with proper
  indentation.
- `emacsclient` commands MUST be run via the Bash tool.
- Elisp files used for testing MUST start with `;;; -*-
  lexical-binding: t -*-`. Loading one without it pops up a
  `*Warnings*` window in the user's session.
- Evaluation SHOULD NOT disturb the user's session: no `*Warnings*` or
  other pop-up buffers, no `display-buffer`/`pop-to-buffer` side
  effects, and no minibuffer prompts (`read-string`, `y-or-n-p`,
  `completing-read`, ...). Stub prompting functions with `cl-letf`
  when testing code that prompts. Prefer reading forms and `(eval FORM
  t)` over `load-file`. If editing a buffer is required, it is
  RECOMMENDED to use the `clone-indirect-buffer` and
  `edit-indirect-buffer` commands.

## Sharing Emacs with the user

The server is the Emacs the user is typing in, and Lisp runs on its
one main thread. While an evaluation runs, the user cannot type,
scroll, or save. Long, looping, or input-driving evaluations look like
a crash and can cost the user their work.

### Do not block

- Each `--eval` SHOULD finish within about 0.2 seconds, and MUST NOT
  knowingly take longer than 1 second. Split longer work over several
  calls, e.g. one ERT test per call, so that input is handled between
  them.
- Slow programs (`jj`, `git`, network, large searches) SHOULD run from
  the Bash tool. If Emacs has to start them, use `make-process` and
  collect the result in a later call, not `call-process`,
  `process-file`, or `shell-command`.
- You MUST NOT wait inside Emacs with `sleep-for`, `sit-for`, or an
  `accept-process-output` loop. Return, then poll with another short
  call.
- Wrap work of uncertain length in `while-no-input`, so that the
  user's next key aborts it. It returns `t` when that happens. Do not
  rely on it for code that must not be left half done.
- Timeouts do not protect the user. Killing the client (`timeout 5
  emacsclient ...`, `--timeout`) leaves the evaluation running in the
  server, and `with-timeout` cannot interrupt Lisp that never waits.
  Still use `timeout`, so that your own session does not hang too.

### Do not take over the user's input or display

- You MUST NOT simulate input in the user's Emacs:
  `execute-kbd-macro`, `unread-command-events`, `recursive-edit`, or
  opening a transient. These share the command loop with the user's
  keys. Test the function behind the key, or use a throwaway Emacs.
- You MUST NOT change the selected window, window layout, current
  buffer, point, or evil state that the user sees. Work in
  `with-temp-buffer` or `with-current-buffer`; `save-window-excursion`
  restores the layout, but the user can still see it flicker.
- You MUST NOT save, revert, kill, or edit buffers you did not create,
  unless asked.
- Undo what you add: buffers, processes, timers, hooks, advice, and
  test definitions. Use `unwind-protect`, because the user may quit
  halfway through.

### When something goes wrong

- `*ERROR*: Quit` usually means that the user pressed `C-g` to get
  Emacs back. You MUST NOT rerun the same evaluation. Find out why it
  blocked, and make it shorter first.
- If a call hangs or times out, you MUST NOT send more work. Inspect
  from outside with `ps`, then probe once with `timeout 5 emacsclient
  --eval t`.
- If the work cannot be kept short and invisible, move it to a
  throwaway Emacs. If it needs the user's own state, you MUST ask
  first: say what it will do and for how long, or give the user the
  steps to try by hand.

## Throwaway Emacs for disruptive tests

Test suites, simulated keystrokes, menus, and anything slow or likely
to hang SHOULD run in a separate daemon. No permission is needed.

```sh
S=agent-test                # server name; never "server"
D=/path/to/session/scratch  # see the scratch directory rules
mkdir -p "$D/emacs"
# The binary the user runs; the one on PATH may be another build.
E=$(emacsclient --eval '
(expand-file-name invocation-name invocation-directory)' | tr -d '"')
"$E" -Q --init-directory="$D/emacs" --daemon="$S"
timeout 60 emacsclient -s "$S" --eval '
(progn
  (add-to-list (quote load-path) "/path/to/package")
  (load "/path/to/test-file.el" nil t))'
timeout 5 emacsclient -s "$S" --eval '(kill-emacs)'
```

- Every call MUST pass `-s NAME`. Without it the call goes to the
  user's Emacs, where `(kill-emacs)` would end their session.
- You MUST pass `-Q` and an `--init-directory` in the scratch
  directory. Otherwise it reads the user's configuration, and packages
  may overwrite their history and state files.
- You MUST shut it down when done. If it hangs, kill the PID (process
  ID) whose arguments contain your `--daemon=NAME`; you MUST NOT use
  `pkill emacs` or `killall emacs`.
- It does not have the user's configuration. A pass there does not
  prove that the code works in the user's Emacs, so say which one you
  tested in.
