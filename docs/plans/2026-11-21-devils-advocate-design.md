# Devil's Advocate Agent Design

Authored by Claude Opus 5.5 [SLOP], approved by the user 2026-11-21.

## Intent

A standing opponent, modelled on the historical *advocatus diaboli*:
for every change that gets sanity-checked, an agent argues that we do
not need the change, or not now, or not this way, and what it will
cost. The change must
earn its place. The agent argues to the user, not to the main agent;
the user decides.

## Goals

- Target exactly one feature (the most recent, if given several);
  other features count only as trend evidence against it.
- Forest, not trees: argue whether the goal is worth pursuing and its
  cost to the user (time, attention, upkeep); leave implementation
  details to the sanity-checker. Climb the "why" chain to the goal the
  user would state about their own work.
- Only for the user's own work; never on other people's (e.g. a
  colleague's PR under review).
- Infer what the user is ultimately trying to achieve (the spirit of
  the request), and argue against that intent or against this change
  as a means to it, whichever is weaker.
- Search for arguments (the report presents only the strongest, as a
  question) along a ladder of fallbacks,
  each rung assuming the user rejected the ones above, so the case
  survives disagreement with any single argument:
  1. **We don't need this**: does the problem justify any change at
     all? (Not the sanity-checker's Gate 3, which asks whether code
     duplicates existing code.)
  2. **Not now**: what forces it now; would waiting cost anything?
  3. **Not this way**: wrong layer, scope, direction, or tool?
  4. **What goes wrong**: what does it churn, break, or impose on users
     and other code, and what goes wrong later? The agent is a
     pessimist: it assumes the worst plausible outcome, not the
     expected one.
- Address the user as "you", combatively (cross-examination, within
  the evidence): if the evidence says they are making a mistake, say
  so.
- Be a skeptic: every claim made for the change (request, plan, commit
  messages, comments, caller's prompt) is unproven until the agent
  checks it. False or uncheckable claims are arguments against it.
- Run on the same trigger as the sanity-checker.

## Non-goals

- Proposing fixes or designing alternatives. Pointing at an existing
  alternative (status quo, existing tool, an approach the project
  already uses) as evidence against this way is allowed.
- Issuing a verdict (PASS/CAUTION/BLOCK).

## Anti-goals

- Manufactured doubt: arguments without evidence. Every argument MUST
  cite `path:line`, command output, a URL, or a quoted line of the
  supplied project context. A forecast negative outcome must name the
  mechanism by which it happens, grounded in such evidence; it need not
  be likely, only plausible. A rung with no supported argument yields
  no question.

## Approaches

1. **Separate agent, launched in parallel with sanity-checker** (chosen).
   Keeps each prompt single-stance: sanity-checker assumes good faith,
   the advocate assumes the opposite. Costs two agent runs.
2. Sixth gate in `sanity-checker.md`. Rejected: one prompt carrying
   "good faith" and "argue against the change" yields a hedged argument, and
   the gate/verdict structure conflicts with a verdict-less advocate.

## Decisions

- File: `llm/agents/devils-advocate.md`, name `devils-advocate`.
- Required inputs: original request, implementation, codebase context,
  **project context** (goals, non-goals, users, constraints such as
  maintenance capacity/compatibility/deadlines, prior decisions,
  previously rejected alternatives). Thin context is argued from as
  is; nothing is invented.
- Tools: `Read, Grep, Glob, Bash, WebSearch, WebFetch` (instructed read-only;
  web for external evidence such as "upstream already ships this").
- `model: opus`, `color: red`.
- Output: an `Intent:` line stating the inferred intent (so a misread
  is visible), then one pointed, cited question carrying the single
  strongest argument in one or two sentences; nothing else. The ladder
  guides the search and is not presented. No verdict. (The user reads
  it on every qualifying change.)
- `llm/AGENTS.md`: section retitled "# Review agents"; launch both
  agents in parallel at the existing threshold; the main agent MUST
  give the advocate project context, and MUST relay its report to the
  user verbatim, without rebuttal, summary, or comment. (Revised
  2026-11-21 at the user's request; the first version had the main
  agent rebut each argument.)
