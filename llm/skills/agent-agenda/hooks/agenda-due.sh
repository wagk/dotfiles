#!/usr/bin/env bash
# [SLOP] written by Claude (AI).
# Claude Code SessionStart hook: surface agent-agenda items whose time has come,
# so a session started on/after that date resumes the work without being asked.
# Silent when nothing is due. Never fails the session: errors become context.
set -uo pipefail

store="${AGENT_AGENDA_DIR:-$HOME/.local/share/agent-agenda}"
agenda="$store/AGENDA.md"
event="$(jq -r '.hook_event_name // empty' 2>/dev/null)"
event="${event:-SessionStart}"

[[ -r "$agenda" ]] || exit 0

now="$(date +%s)"
due=() bad=()
# Item grammar (see SKILL.md): "- [ ] <ISO 8601 timestamp with timezone> <slug>: <action>".
# The timezone is required so an item means the same instant on every host;
# the strict regex also stops `date -d` from accepting junk like "12" or "--".
ts='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]+)?)?(Z|[+-][0-9]{2}:?[0-9]{2})'
re="^- \\[ \\] ($ts) [a-z0-9-]+: .+\$"
# `|| [[ -n $line ]]` keeps a final line that lacks a trailing newline.
while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    [[ "$line" =~ ^-\ \[\ \]\  ]] || continue  # only open items
    if [[ "$line" =~ $re ]] && t="$(date -d "${BASH_REMATCH[1]}" +%s 2>/dev/null)"; then
        (( t <= now )) && due+=("$line")
    else
        bad+=("$line")
    fi
done <"$agenda"

(( ${#due[@]} + ${#bad[@]} )) || exit 0

msg="agent-agenda: $agenda has items for the user's attention."
(( ${#due[@]} )) && msg+=$'\nDue:\n'"$(printf '%s\n' "${due[@]}")"
(( ${#bad[@]} )) && msg+=$'\nMalformed (fix per the agent-agenda skill):\n'"$(printf '%s\n' "${bad[@]}")"
msg+=$'\nTell the user about these in your first reply and ask before acting on them. Use the agent-agenda skill.'

jq -n --arg e "$event" --arg c "$msg" '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
