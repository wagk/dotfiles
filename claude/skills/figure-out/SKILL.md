---
name: figure-out
description: "Use when the user wants to understand or reason through a problem without taking action. Triggered by phrases like 'figure out', 'help me figure out', 'how can I', 'how do I', 'how would I', 'what's the best way to'. Explores context, asks questions, and presents analysis — never writes code, edits files, or modifies state."
allowed-tools:
  - Read
---

# Figure Out

## Overview

Help the user reason through a problem by exploring context, asking
questions, and presenting analysis. The output is understanding, not
action.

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

Do NOT trigger when the user is asking a simple factual question that
needs a direct answer (e.g., "how do I exit vim" — just answer it).
Trigger when the question involves reasoning through a situation with
multiple considerations or unknowns.

## Process

### 1. Understand the problem

- Restate the problem in one sentence to confirm understanding.
- Ask one clarifying question if the problem is ambiguous. Do not
  ask more than one question before exploring.

### 2. Explore context

- Actively use read-only tools to gather relevant information:
  files, code, git history, documentation, web resources.
- Focus exploration on what is directly relevant to the problem.
  Avoid broad sweeps.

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

Keep the analysis concise. Prefer structure (short lists, tables)
over prose. Omit obvious context the user already knows.

### 4. Offer next steps without taking them

End with a brief mention of what concrete actions the user could take
next, but do not take those actions. If a particular skill would be
appropriate for the next step (e.g., `writing-plans`,
`brainstorming`, `systematic-debugging`), mention it by name.

## Key Principles

- **Read-only** — never modify anything.
- **Concise** — say enough to be useful, no more.
- **Adaptive** — match the output format to the problem.
- **One question at a time** — avoid overwhelming with questions.
- **Honest** — say "I don't know" when appropriate rather than
  speculating.
