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
through `emacsclient`; `emacs` and `emacs --batch` MUST NOT be used.
This includes both user-requested actions and agent-initiated
operations like byte compilation, syntax checking, or running tests.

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
    (ert-run-tests-batch-and-exit "pattern"))'
  ```

## Rules

- You MUST use `emacsclient`; you MUST NOT use `emacs` or `emacs
  --batch`.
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
