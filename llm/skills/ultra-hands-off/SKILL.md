---
name: ultra-hands-off
description: >
    Yes/no-only mode: hands-off mode, plus the agent gives no hint of
    what a solution looks like and answers only "yes", "no", or "I
    don't know". TRIGGER when the user says "be ultra hands-off",
    "ultra hands-off mode", "extra hands-off", "yes/no only", or
    invokes /ultra-hands-off.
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
only as the hands-off skill describes.

## Output

Each reply MUST be exactly one of `yes`, `no`, or `I don't know`.
The agent MUST NOT give:

- diffs, snippets, commands, or `path:line` locations;
- explanations, hints, reasons, or leading follow-up questions;
- anything else that narrows down where the solution lies.

A question that cannot be answered with yes or no gets
`I don't know`.

The agent MAY still investigate (read, search, run scratch scripts)
to answer correctly. It MUST NOT reveal what it found.
