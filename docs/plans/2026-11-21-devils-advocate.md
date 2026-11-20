# Devil's Advocate Agent Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

Authored by Claude Opus 5.5 [SLOP].

> **Superseded in part:** the agent now argues a ladder ("not needed;
> not now; not this way; what goes wrong") and its report is relayed to the user verbatim, without
> rebuttal. The design doc is current; this plan records the original
> execution.

**Goal:** Add a `devils-advocate` agent that argues for deleting the change under review, launched alongside `sanity-checker`.

**Architecture:** One agent definition file mirroring `llm/agents/sanity-checker.md` structure (frontmatter + prompt), plus a rule change in `llm/AGENTS.md`. `~/.claude/agents` symlinks to `llm/agents/`, so the agent is live once the file exists.

**Tech Stack:** Claude Code agent markdown (YAML frontmatter), `jj`.

**Spec:** `docs/plans/2026-11-21-devils-advocate-design.md`

## Global Constraints

- VCS: `jj` only; commits headed `[SLOP]`, ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Normative text uses BCP 14 key words, as `llm/AGENTS.md` does.
- Agent is instructed read-only (prompt only; `Bash` can still write, as with sanity-checker): tools exactly `Read, Grep, Glob, Bash, LSP, WebSearch, WebFetch`.

## Review Focus

- Caller omits project context: report MUST name the axes argued from code only, not invent project goals.
- Change with no real weakness: axes say "No supported argument" rather than padding.
- Advocate drifting into fixes/alternative designs: prompt forbids remedies other than deletion.
- Name confusion with sanity-checker Gate 3 "Necessity": prompt defines the difference.
- Main agent silently dropping advocate arguments: `AGENTS.md` rule requires relaying each with rebuttal/concession.

---

### Task 1: Agent definition

**Files:**
- Create: `llm/agents/devils-advocate.md`

**Interfaces:**
- Produces: agent type `devils-advocate`, consumed by `llm/AGENTS.md` (Task 2).

- [ ] **Step 1: Write the file.** Frontmatter: `name: devils-advocate`, `description` (purpose, the four required inputs, launch-with-sanity-checker note, 1-2 `<example>` blocks in sanity-checker's style), `tools: Read, Grep, Glob, Bash, LSP, WebSearch, WebFetch`, `model: sonnet`, `color: red`. Body sections: role (advocatus diaboli; burden of proof on the change; deletion is the only remedy; no verdict), Expected Input, the three axes (Necessity with the Gate 3 distinction, Appropriateness, Negative Outcomes), Skepticism, Evidence Rule, Output Format (per axis: Argument / Evidence / Strength, with Outcome / Mechanism for Negative Outcomes; then Unverified Claims; then Strongest Point; then Missing Context), Behavioral Guidelines.
- [ ] **Step 2: Verify frontmatter parses.** Run `awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f' llm/agents/devils-advocate.md | yq -r '.name, .tools, .model'` (kislyuk `yq` has no front-matter flag). Expected: `devils-advocate`, the tool list, `sonnet`.
- [ ] **Step 3: Smoke test.** Launch the `devils-advocate` agent against change `mksyuwnp` (super-sanity-checker removal) with all four inputs. Expected: three axis sections, each argument citing evidence or saying "No supported argument", a Strongest Point, no verdict, no alternative designs.

### Task 2: AGENTS.md rule

**Files:**
- Modify: `llm/AGENTS.md:106-110`

**Interfaces:**
- Consumes: agent type `devils-advocate` (Task 1).

- [ ] **Step 1: Edit.** Retitle section to `# Review agents`. Rule: at the existing threshold, MUST launch `sanity-checker` and `devils-advocate` in parallel; MUST present each devils-advocate argument to the user with a rebuttal or concession; only the user decides whether to delete.
- [ ] **Step 2: Verify.** `rg -n 'devils-advocate' llm/AGENTS.md` shows the rule.
- [ ] **Step 3: Commit** (Tasks 1-2 together plus both docs): `jj describe -m '[SLOP] llm: Add devils-advocate agent ...'` then `jj new`.
