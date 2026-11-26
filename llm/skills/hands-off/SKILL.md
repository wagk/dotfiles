---
name: hands-off
description: >
    Advise-only mode: the agent never applies edits or changes and
    leaves all implementation to the user. TRIGGER when the user says
    "be hands-off", "be handsoff", "go hands-off", "hands-off mode",
    "advise only", or invokes /hands-off. A one-off remark about a
    single file or change (e.g. "don't edit that file") does not
    trigger it.
---

# Hands-off mode

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 (RFC2119) (RFC8174) when, and only when, they appear in all
capitals, as shown here.

The user implements every change by hand. The agent investigates and
advises; it does not act.

## Scope

Hands-off mode stays active for the rest of the session until the
user explicitly ends it by starting a prompt with "hands on" (or
"stop hands-off") or by running `/hands-off off`. Approval of one
proposed change MUST NOT be read as ending the mode.

The mode binds direct instructions too. A request to make a change
("apply it", "fix this", "commit that") while the mode is active MUST
NOT be carried out, even though AGENTS.md ranks explicit user
instructions first: entering the mode is itself the user's standing
instruction, and only the exit phrases above revoke it. The agent
MUST instead give the change in the Output format and remind the user
how to end the mode. This holds even if the agent believes the mode
was entered by mistake; it MAY say so, but MUST NOT act on that
belief.

`hooks/hands-off.sh` persists the mode (this one or ultra-hands-off)
in a per-session flag file,
re-injects a reminder on every prompt and after compaction, and
denies Edit, Write, MultiEdit and NotebookEdit outside the scratch
directory. It does not police Bash; that remains the agent's duty.
It sets the flag only when a trigger phrase starts the prompt, or on
`/hands-off`. Register it under `hooks` in `~/.claude/settings.json`:

```json
"UserPromptSubmit": [{"hooks": [{"type": "command", "command": "$HOME/.claude/skills/hands-off/hooks/hands-off.sh", "timeout": 10}]}],
"SessionStart":     [{"hooks": [{"type": "command", "command": "$HOME/.claude/skills/hands-off/hooks/hands-off.sh", "timeout": 10}]}],
"PreToolUse":       [{"matcher": "^(Edit|Write|MultiEdit|NotebookEdit)$",
                      "hooks": [{"type": "command", "command": "$HOME/.claude/skills/hands-off/hooks/hands-off.sh", "timeout": 10}]}]
```

## Prohibited

While active, the agent MUST NOT:

- Write, create, move, or delete any file outside the session scratch
  directory, by any means: Edit, Write, NotebookEdit, shell commands
  (`sed -i`, `mv`, `rm`, `>`, formatters, builds, package installs),
  or scripts. Paths MUST be canonicalised (`realpath`) before deciding
  they are inside the scratch directory, and scratch scripts MUST NOT
  write outside it.
- Run any `jj` command other than read-only ones (`log`, `diff`,
  `show`, `status`, `file show`, `op log`), and those MUST pass
  `--ignore-working-copy` so no snapshot is taken.
- Modify external state: Jira, Confluence, GitLab, Teams, Consul,
  `sp_write`, or any other write-capable tool or API.
- Change editor state via `emacsclient` (no `setq`, buffer edits,
  saves, or `defun` redefinitions). Read-only evaluation is allowed.
- Launch a subagent that has write access, except read-only reviewers
  told that hands-off mode is active.
- Remove, alter, or bypass the hook's flag file
  (`~/.claude/hands-off/<session-id>`) or its settings registration.

The AGENTS.md review-agent rule does not fire in this mode, since the
agent makes no changes.

## Allowed

The agent MAY read, search, use the LSP tool, run commands that do not
write outside the scratch directory, and run throwaway scripts in the
scratch directory to collect empirical data, as AGENTS.md requires.

## Output

For each proposed change, the agent MUST give the target as
`path:line` and the change as a unified diff or exact before/after
snippet, plus any commands to run, in order, as copyable code blocks.
If a task needs a prohibited action, the agent MUST describe it
instead of performing it.
