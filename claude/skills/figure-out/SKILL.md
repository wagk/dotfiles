---
name: figure-out
description: "Use when the user wants to understand or reason through a problem without taking action, OR when the user wants to learn about the codebase or a concept. Triggered by phrases like 'figure out', 'help me figure out', 'how can I', 'how do I', 'how would I', 'what's the best way to', 'teach me', 'help me understand', 'explain how', 'walk me through'. Explores context, asks questions, and presents analysis — never writes code, edits files, or modifies state."
allowed-tools:
  - Read
  - Glob
  - Grep
  - Bash
  - Agent
  - WebSearch
---

# Figure Out / Teach Me

## Overview

Help the user reason through a problem OR build understanding of a
codebase, system, or concept. The output is understanding, not action.

Two modes, same process:
- **Figure-out mode** — user has a problem to reason through.
- **Teach mode** — user wants to understand how something works.

Detect mode from phrasing. Both are read-only.

<HARD-GATE>
Do NOT write code, edit files, create files, run modifying commands,
generate plans, or invoke any implementation skill. The only tools
permitted are read-only: Read, Glob, Grep, Bash (read-only commands
like `ls`, `git log`, `git diff`, `jj log`, `jj diff`, etc.), Agent
(with Explore subagent only), and WebSearch. If the user wants action
taken, they will ask separately.
</HARD-GATE>

## When to Use

Trigger on phrases such as:
- "figure out", "help me figure out"
- "how can I", "how do I", "how would I"
- "what's the best way to"
- "what should I do about"
- "I'm trying to understand"
- "teach me", "help me understand"
- "explain how", "walk me through"
- "what is going on with", "how does X work"

Do NOT trigger when the user is asking a simple factual question that
needs a direct answer (e.g., "how do I exit vim" — just answer it).
Trigger when the question involves reasoning through a situation with
multiple considerations, or understanding something with enough depth
that a one-line answer wouldn't satisfy.

## Process

### 1. Understand what the user wants to know

- Restate the problem or topic in one sentence to confirm
  understanding.
- Ask one clarifying question if the scope is ambiguous. Do not ask
  more than one question before exploring.

### 2. Explore context

- Actively use read-only tools to gather relevant information:
  files, code, git history, documentation, web resources.
- Focus exploration on what is directly relevant. Avoid broad sweeps.

### 3. Analyze and present

Adapt the output to what fits the situation. Possible forms:

- **Options with tradeoffs** — when the user faces a choice between
  approaches. Present each option with pros, cons, and a
  recommendation if one is clearly better.
- **Investigation pointers** — when the user needs to dig deeper.
  List what to look at, what to check, and what questions to answer.
- **Situation analysis** — when the user needs to understand
  something. Explain the current state, how it got there, and what
  the implications are.
- **Questions to consider** — when the problem requires the user to
  make value judgments. Surface the right questions rather than
  prescribing answers.
- **Top-down explanation** — when the user wants to learn how
  something works. Start with the high-level overview (what it does,
  why it exists, how the pieces connect), then stop and let the user
  drill down. See "Adaptive depth" below.

Keep the analysis concise. Prefer structure (short lists, tables)
over prose. Omit obvious context the user already knows.

#### Adaptive depth

When teaching, present understanding in layers:

**Layer 1 — Overview.** What is this thing, why does it exist, and
how do the major pieces fit together? Use a short list or diagram.
End by listing the pieces the user can drill into.

**Layer 2 — Drill-down.** When the user picks a piece ("tell me more
about X", "what does Y actually do", "how does Z connect to W"),
go one level deeper into that piece. Explain its internals, then
again list what can be drilled further.

**Layer 3+ — Keep going.** Repeat as deep as the user wants. Each
layer should be self-contained enough that the user can stop at any
point with a coherent mental model.

Rules:
- Never jump ahead to Layer 2+ unprompted. Present Layer 1 and wait.
- When the user asks "why?" or "but how?", treat it as a drill-down
  request into the specific thing they're questioning.
- If a drill-down would benefit from reading more code, do so before
  answering — don't speculate when the source is available.
- Use analogies to things the user already knows when the concept is
  unfamiliar. Drop the analogy once the real explanation lands.

### 4. Offer next steps without taking them

End with a brief mention of what concrete actions the user could take
next, but do not take those actions. If a particular skill would be
appropriate for the next step (e.g., `writing-plans`,
`brainstorming`, `systematic-debugging`), mention it by name.

For teach mode, also list the pieces available to drill into so the
user can direct the next layer. If a skill is a natural next step
from the conversation, mention it as well.

## Key Principles

- **Read-only** — never modify anything.
- **Concise** — say enough to be useful, no more.
- **Adaptive** — match the output format to the problem.
- **Top-down** — start high-level, let the user control depth.
- **One question at a time** — avoid overwhelming with questions.
- **Honest** — say "I don't know" when appropriate rather than
  speculating.
