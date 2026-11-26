#!/usr/bin/env bash
# Claude Code hook that keeps hands-off (or ultra-hands-off) mode active
# once triggered. One script handles every event; register it for
# UserPromptSubmit, SessionStart and PreToolUse (matcher
# Edit|Write|MultiEdit|NotebookEdit).
#
# State is a per-session flag file holding the mode name, so the mode
# survives compaction and resume but does not leak into other sessions.
set -euo pipefail

state_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/hands-off"
input="$(cat)"
event="$(jq -r '.hook_event_name // empty' <<<"$input")"
sid="$(jq -r '.session_id // empty' <<<"$input")"

# A malformed id must not become a path outside state_dir.
[[ "$sid" =~ ^[A-Za-z0-9_-]+$ ]] || exit 0
flag="$state_dir/$sid"

exit_hint='Only the user can end this mode, by starting a prompt with
"hands on" or running "/hands-off off" or "/ultra-hands-off off".'

declare -A reminder=(
    [hands-off]="HANDS-OFF MODE ACTIVE. Follow the hands-off skill: advise only.
Do not edit, create, move or delete files outside the session scratch
directory, do not run mutating jj commands, and do not change external
or editor state. Give each change as path:line plus a diff or exact
snippet for the user to apply. This binds direct requests to apply,
fix or commit as well: do not carry them out, and do not touch the
flag file. $exit_hint"
    [ultra]="ULTRA HANDS-OFF MODE ACTIVE. Follow the ultra-hands-off skill.
Every hands-off prohibition applies: no file, jj, external or editor
changes, even on direct request, and do not touch the flag file.
Investigate until the answer is verified, then reply with exactly one
of: yes, no, not a yes/no question, or I don't know (only if
investigation could not settle it). Give no diffs, snippets, commands,
locations, hints or explanations. $exit_hint"
)

declare -A deny_advice=(
    [hands-off]="Give the change to the user as a diff instead."
    [ultra]="Reply only yes, no, not a yes/no question, or I don't know."
)

set_mode() { mkdir -p "$state_dir" && printf '%s\n' "$1" >"$flag"; }

# An empty or unknown flag (e.g. from an older version) means plain hands-off.
mode() {
    local m
    m="$(head -n1 "$flag" 2>/dev/null || true)"
    [[ -n "$m" && -n "${reminder[$m]+x}" ]] && echo "$m" || echo hands-off
}

emit_context() {
    jq -n --arg e "$1" --arg c "${reminder[$(mode)]}" \
        '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
}

case "$event" in
UserPromptSubmit)
    # Lowercase and collapse whitespace so multi-line prompts match.
    prompt="$(jq -r '.prompt // ""' <<<"$input" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' ' ')"
    # Slash commands arrive as <command-name>/x</command-name><command-args>..</command-args>.
    if [[ "$prompt" =~ \<command-name\>[[:space:]]*/(ultra-)?hands-off[[:space:]]*\</command-name\> ]]; then
        cmd_mode="$([[ -n "${BASH_REMATCH[1]}" ]] && echo ultra || echo hands-off)"
        if [[ "$prompt" =~ \<command-args\>[[:space:]]*off[[:space:]]*\</command-args\> ]]; then
            rm -f "$flag"
        else
            set_mode "$cmd_mode"
        fi
    # All phrases are anchored to the prompt start so a phrase used in
    # passing (or quoted in an injected agent message) does not flip the mode.
    elif [[ "$prompt" =~ ^[[:space:]]*(hands[\ -]on|(stop|end)[\ ](ultra[\ ])?hands[\ -]?off)([^a-z]|$) ]]; then
        rm -f "$flag"
    elif [[ "$prompt" =~ ^[[:space:]]*(be[\ ]ultra[\ ]hands[\ -]?off|ultra[\ ]hands[\ -]?off[\ ]mode|extra[\ ]hands[\ -]?off|yes/no[\ ]only)([^a-z]|$) ]]; then
        set_mode ultra
    elif [[ "$prompt" =~ ^[[:space:]]*(be[\ ]hands[\ -]?off|go[\ ]hands[\ -]?off|hands[\ -]?off[\ ]mode|advise[\ ]only)([^a-z]|$) ]]; then
        set_mode hands-off
    fi
    [[ -e "$flag" ]] && emit_context UserPromptSubmit
    ;;
SessionStart)
    [[ -e "$flag" ]] && emit_context SessionStart
    ;;
PreToolUse)
    [[ -e "$flag" ]] || exit 0
    path="$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' <<<"$input")"
    scratch="$(realpath -m "${TMPDIR:-$HOME/tmp}")/agent-"
    if [[ -n "$path" && "$(realpath -m "$path")" == "$scratch"*/* ]]; then
        exit 0
    fi
    jq -n --arg r "$(mode) mode is active: ${path:-this file} is outside the scratch directory. ${deny_advice[$(mode)]}" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    ;;
esac
exit 0
