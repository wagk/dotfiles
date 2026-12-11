---
name: global-memory
description: >
    Rules for writing cross-project memories under
    `~/.claude/projects/__global__/memory/`. TRIGGER before creating,
    updating, or deleting a file there, or when the user asks for a
    memory to be global or cross-project. Not for an agent's
    per-project memory.
---

# Global memory

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
"SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
"OPTIONAL" in this document are to be interpreted as described in
BCP 14 (RFC2119) (RFC8174) when, and only when, they appear in all
capitals, as shown here.

Global memories live in `~/.claude/projects/__global__/memory/`, next
to Claude Code's per-project memory directories
(`~/.claude/projects/<project>/memory/`) and in the same format. The
directory lives outside the dotfiles repository so that personal notes
are not published.

## When to write

- You MUST write there when the user asks for a memory to be global
  or cross-project. You MAY write there unprompted only when a fact
  clearly does not depend on the current project.
- Facts tied to one project MUST go to that project's memory instead.
- You MUST NOT store secrets, credentials, or tokens there.
- You MUST NOT save what a repository already records (code
  structure, past fixes, history) or what only matters to the current
  conversation.

## Format

Each memory MUST be one Markdown file holding one fact, named
`<slug>.md` with a short kebab-case slug, with this frontmatter:

```markdown
---
name: <slug>
description: <one-line summary, used to decide relevance during recall>
metadata:
  type: user | feedback | project | reference
---

<the fact>
```

- `user`: who the user is (role, expertise, preferences).
- `feedback`: guidance on how to work, both corrections and confirmed
  approaches.
- `project`: ongoing work, goals, or constraints; convert relative
  dates to absolute ones.
- `reference`: pointers to external resources (URLs, dashboards,
  tickets).
- For `feedback` and `project`, the fact MUST be followed by a
  `**Why:**` line and a `**How to apply:**` line.
- Link related memories with `[[<slug>]]`. A link to a memory that
  does not exist yet is allowed; it marks something worth writing.

## Index

- You SHOULD create `MEMORY.md` if it does not exist.
- `MEMORY.md` MUST index every memory file, one line each:
  `- [Title](file.md) -- hook`. It MUST NOT have frontmatter or hold
  memory content.

## Maintenance

- Before writing, you MUST check for a file that already covers the
  fact, and update it rather than add a duplicate.
- You MUST delete a memory once it is known to be wrong, and remove
  its index line.
