#!/usr/bin/env bash
# Claude Code hook that keeps hands-off mode active once triggered.
# One script handles every event; register it for UserPromptSubmit,
# SessionStart and PreToolUse (matcher Edit|Write|MultiEdit|NotebookEdit).
#
# State is a per-session flag file, so the mode survives compaction and
# resume but does not leak into other sessions.
set -euo pipefail

state_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/hands-off"
input="$(cat)"
event="$(jq -r '.hook_event_name // empty' <<<"$input")"
sid="$(jq -r '.session_id // empty' <<<"$input")"

# A malformed id must not become a path outside state_dir.
[[ "$sid" =~ ^[A-Za-z0-9_-]+$ ]] || exit 0
flag="$state_dir/$sid"

reminder='HANDS-OFF MODE ACTIVE. Follow the hands-off skill: advise only.
Do not edit, create, move or delete files outside the session scratch
directory, do not run mutating jj commands, and do not change external
or editor state. Scratch files only collect evidence. Give each change
as path:line plus prose or pseudocode; never a diff, exact code or
ready-to-run script that applies it. This binds direct requests to apply,
fix or commit as well: do not carry them out, and do not touch the
flag file. Only the user can end this mode, by starting a prompt with
"hands on" or running "/hands-off off".'

emit_context() {
    jq -n --arg e "$1" --arg c "$reminder" \
        '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
}

case "$event" in
UserPromptSubmit)
    # Lowercase and collapse whitespace so multi-line prompts match.
    prompt="$(jq -r '.prompt // ""' <<<"$input" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' ' ')"
    # Slash commands arrive as <command-name>/x</command-name><command-args>..</command-args>.
    if [[ "$prompt" =~ \<command-name\>[[:space:]]*/hands-off[[:space:]]*\</command-name\> ]]; then
        if [[ "$prompt" =~ \<command-args\>[[:space:]]*off[[:space:]]*\</command-args\> ]]; then
            rm -f "$flag"
        else
            mkdir -p "$state_dir" && : >"$flag"
        fi
    # Both directions are anchored to the prompt start so a phrase used in
    # passing (or quoted in an injected agent message) does not flip the mode.
    elif [[ "$prompt" =~ ^[[:space:]]*(hands[\ -]on|stop[\ ]hands[\ -]?off|end[\ ]hands[\ -]?off)([^a-z]|$) ]]; then
        rm -f "$flag"
    elif [[ "$prompt" =~ ^[[:space:]]*(be[\ ]hands[\ -]?off|go[\ ]hands[\ -]?off|hands[\ -]?off[\ ]mode|advise[\ ]only)([^a-z]|$) ]]; then
        mkdir -p "$state_dir" && : >"$flag"
    # The bare phrase must stand alone (or end a clause), so prompts that
    # merely start with it, e.g. "hands-off.sh fails" or "hands off that
    # file", do not flip the mode.
    elif [[ "$prompt" =~ ^[[:space:]]*hands[\ -]?off[[:space:]]*([,.:;!?]+([[:space:]]|$)|$) ]]; then
        mkdir -p "$state_dir" && : >"$flag"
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
    jq -n --arg r "Hands-off mode is active: ${path:-this file} is outside the scratch directory. Describe the change to the user as path:line plus prose or pseudocode instead." \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    ;;
esac
exit 0
