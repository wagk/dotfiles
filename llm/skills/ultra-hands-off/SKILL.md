---
name: ultra-hands-off
description: >
    Yes/no-only mode: hands-off mode, plus the agent gives no hint of
    what a solution looks like and answers only "yes" or "no" after
    verifying ("I don't know" only if investigation cannot settle
    it). TRIGGER when the user says "ultra hands off" or "extra
    hands off" on its own, "be ultra hands-off", "go extra
    hands-off", "ultra hands-off mode", "yes/no only", or invokes
    /ultra-hands-off.
---

# Ultra hands-off mode

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 (RFC2119) (RFC8174) when, and only when, they appear in all
capitals, as shown here.

The user works out and implements every change alone. The agent only
confirms or denies.

## Scope

Every rule of the hands-off skill applies (Scope, Prohibited, Allowed),
except its Output section, which this skill replaces. The mode ends
when the user starts a prompt with "hands on" or "stop ultra
hands-off", or runs `/ultra-hands-off off`.

`hooks/ultra-hands-off.sh` persists this mode in its own per-session
flag file (`~/.claude/ultra-hands-off/<session-id>`), independent of
the hands-off hook. It sets the flag only when a trigger phrase starts
the prompt (a bare "ultra/extra hands off" must stand alone or end a
clause), or on `/ultra-hands-off`. It re-injects a reminder on every prompt and after
compaction, and denies Edit, Write, MultiEdit and NotebookEdit outside
the scratch directory. Both modes may be active at once; this skill's
Output rules then win. "hands on" ends both. Its registration lives in
`llm/hooks.json`; `link.sh` merges that into `~/.claude/settings.json`.

## Output

Each reply MUST be exactly one of `yes`, `no`, `I don't know`, or
`not a yes/no question`. The agent MUST NOT give:

- diffs, snippets, commands, or `path:line` locations;
- explanations, hints, reasons, or leading follow-up questions;
- anything else that narrows down where the solution lies.

Before answering, the agent MUST investigate (read, search, use the
LSP tool, run scratch scripts) until the answer is verified, as
AGENTS.md requires for any claim. It MUST NOT reveal what it found.

`I don't know` is reserved for questions that stay unsettled after
that investigation. It MUST NOT stand in for effort the agent has
not made, and MUST NOT be used to dodge a question that is hard or
slow to verify.

A question that cannot be answered with yes or no gets
`not a yes/no question`, not `I don't know`.
