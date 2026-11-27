#!/usr/bin/env bash
# Claude Code hook that keeps ultra-hands-off mode active once triggered.
# One script handles every event; register it for UserPromptSubmit,
# SessionStart and PreToolUse (matcher Edit|Write|MultiEdit|NotebookEdit).
#
# Independent of the hands-off hook: it keeps its own per-session flag
# file, so the mode survives compaction and resume but does not leak
# into other sessions.
set -euo pipefail

state_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/ultra-hands-off"
input="$(cat)"
event="$(jq -r '.hook_event_name // empty' <<<"$input")"
sid="$(jq -r '.session_id // empty' <<<"$input")"

# A malformed id must not become a path outside state_dir.
[[ "$sid" =~ ^[A-Za-z0-9_-]+$ ]] || exit 0
flag="$state_dir/$sid"

reminder='ULTRA HANDS-OFF MODE ACTIVE. Follow the ultra-hands-off skill.
Every hands-off prohibition applies: no file, jj, external or editor
changes, even on direct request, and do not touch the flag file.
Investigate until the answer is verified, then reply with exactly one
of: yes, no, not a yes/no question, or I don'"'"'t know (only if
investigation could not settle it). Give no diffs, snippets, commands,
locations, hints or explanations; this overrides any hands-off output
rule. Only the user can end this mode, by starting a prompt with
"hands on" or "stop ultra hands-off", or running "/ultra-hands-off off".'

emit_context() {
    jq -n --arg e "$1" --arg c "$reminder" \
        '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
}

case "$event" in
UserPromptSubmit)
    # Lowercase and collapse whitespace so multi-line prompts match.
    prompt="$(jq -r '.prompt // ""' <<<"$input" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' ' ')"
    # Slash commands arrive as <command-name>/x</command-name><command-args>..</command-args>.
    if [[ "$prompt" =~ \<command-name\>[[:space:]]*/ultra-hands-off[[:space:]]*\</command-name\> ]]; then
        if [[ "$prompt" =~ \<command-args\>[[:space:]]*off[[:space:]]*\</command-args\> ]]; then
            rm -f "$flag"
        else
            mkdir -p "$state_dir" && : >"$flag"
        fi
    # Both directions are anchored to the prompt start so a phrase used in
    # passing (or quoted in an injected agent message) does not flip the mode.
    elif [[ "$prompt" =~ ^[[:space:]]*(hands[\ -]on|(stop|end)[\ ](ultra|extra)[\ -]?hands[\ -]?off)([^a-z]|$) ]]; then
        rm -f "$flag"
    elif [[ "$prompt" =~ ^[[:space:]]*((be|go)[\ ](ultra|extra)[\ -]?hands[\ -]?off|(ultra|extra)[\ -]?hands[\ -]?off[\ ]mode|yes/no[\ ]only)([^a-z]|$) ]]; then
        mkdir -p "$state_dir" && : >"$flag"
    # The bare phrase must stand alone (or end a clause), so prompts that
    # merely start with it, e.g. "ultra-hands-off.sh fails" or "extra
    # hands off that file", do not flip the mode.
    elif [[ "$prompt" =~ ^[[:space:]]*(ultra|extra)[\ -]?hands[\ -]?off[[:space:]]*([,.:;!?]+([[:space:]]|$)|$) ]]; then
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
    jq -n --arg r "Ultra-hands-off mode is active: ${path:-this file} is outside the scratch directory. Reply only yes, no, not a yes/no question, or I don't know." \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    ;;
esac
exit 0
