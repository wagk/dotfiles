---
name: global-memory
description: >
    Rules for writing cross-project memories under
    `${XDG_DATA_HOME:-$HOME/.local/share}/agents/memory/`. TRIGGER
    before creating, updating, or deleting a file there, or when the
    user asks for a memory to be global or cross-project. Not for an
    agent's per-project memory.
---

# Global memory

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 (RFC2119) (RFC8174) when, and only when, they appear in all
capitals, as shown here.

The directory lives outside the dotfiles repository so that personal
notes are not published.

- You SHOULD initialise `MEMORY.md` if it does not exist.
- You MUST write there when the user asks for a memory to be global
  or cross-project. You MAY write there unprompted only when a fact
  clearly does not depend on the current project.
- Each memory MUST be one Markdown file holding one fact, named with
  a short kebab-case slug.
- `MEMORY.md` MUST index every memory file, one line each:
  `- [Title](file.md) -- hook`.
- You SHOULD update an existing memory rather than add a duplicate,
  and MUST delete a memory once it is known to be wrong.
- You MUST NOT store secrets, credentials, or tokens there.
