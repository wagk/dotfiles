#!/usr/bin/env bash
# [SLOP] written by Claude (AI).
# Validate the agent-agenda store and list due items. Needs only bash,
# coreutils (GNU date) and jq, so it runs wherever the hook runs.
#
#   check.sh [check]      print problems, one per line; exit 1 if any
#   check.sh due          print open items whose due time has passed
#   check.sh due --hook   SessionStart hook: JSON context if anything is
#                         due or broken, else nothing; always exit 0
set -uo pipefail

store="${AGENT_AGENDA_DIR:-$HOME/.local/share/agent-agenda}"
mode="${1:-check}"
hook=0; [[ "${2:-}" == --hook ]] && hook=1

# Parse failures first: jq rejects a whole file on one bad line, so report
# which file and skip the semantic checks that would only add noise.
parse_errors() {
    local f err
    for f in entries todo log; do
        [[ -f "$store/$f.jsonl" ]] || continue
        err="$(jq -c . "$store/$f.jsonl" 2>&1 >/dev/null)" || echo "$f.jsonl: parse error: ${err%%$'\n'*}"
    done
}

slurp() { if [[ -f "$store/$1.jsonl" ]]; then jq -sc . "$store/$1.jsonl"; else echo '[]'; fi; }

# Timestamps are fixed-format UTC so that jq can parse them
# (fromdateiso8601 accepts only this form) and compare them as strings.
semantic_problems() {
    jq -nr --argjson e "$(slurp entries)" --argjson t "$(slurp todo)" --argjson l "$(slurp log)" '
      def ts_ok: type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
                 # round-trip: strptime normalizes 02-30 to 03-02 instead of failing
                 and ((try (fromdateiso8601 | todate) catch null) == .);
      def word: "^[a-z0-9-]+$";
      ($e | map(.slug)) as $slugs
      | ($t | INDEX(.id)) as $by
      | (
          ($e | group_by(.slug)[] | select(length > 1) | "entries.jsonl: duplicate slug: \(.[0].slug)"),
          ($e[] | .slug as $s
            | (select(($s | type) != "string" or ($s | test(word) | not)) | "entries.jsonl: bad slug: \($s)"),
              (select(.status | IN("active", "waiting-for-data", "blocked", "closed") | not) | "entries.jsonl: \($s): bad status: \(.status)"),
              (select(.updated | ts_ok | not) | "entries.jsonl: \($s): bad timestamp in updated: \(.updated)")),
          ($t | group_by(.id)[] | select(length > 1) | "todo.jsonl: duplicate id: \(.[0].id)"),
          ($t[] | .id as $i
            | (select(($i | type) != "string" or ($i | test("^[a-z0-9-]+/[a-z0-9-]+$") | not)) | "todo.jsonl: bad id: \($i)"),
              (select(.state | IN("open", "done", "cancelled") | not) | "todo.jsonl: \($i): bad state: \(.state)"),
              (select(.entry | IN($slugs[]) | not) | "todo.jsonl: \($i): unknown entry: \(.entry)"),
              (select(.due != null and (.due | ts_ok | not)) | "todo.jsonl: \($i): bad timestamp in due: \(.due)"),
              (select(.updated | ts_ok | not) | "todo.jsonl: \($i): bad timestamp in updated: \(.updated)"),
              (select((.title | type) != "string" or .title == "") | "todo.jsonl: \($i): missing title"),
              (select((.updated_by | type) != "string" or .updated_by == "") | "todo.jsonl: \($i): missing updated_by"),
              (if (.links | type) != "array" then "todo.jsonl: \($i): links is not an array"
               else .links[] | . as $j
                 | if $by[$j] == null then "todo.jsonl: \($i): unresolved link: \($j)"
                   elif ($by[$j].links // [] | index($i)) == null then "todo.jsonl: \($i) -> \($j): missing backlink"
                   else empty end
               end)),
          ($l | to_entries[] | (.key + 1) as $n | .value
            | (select(.ts | ts_ok | not) | "log.jsonl: line \($n): bad timestamp in ts: \(.ts)"),
              (select((.session | type) != "string" or .session == "") | "log.jsonl: line \($n): missing session"),
              (select((.entry | type) != "string" or .entry == "") | "log.jsonl: line \($n): missing entry"),
              (select((.text | type) != "string" or .text == "") | "log.jsonl: line \($n): missing text"))
        )'
}

problems() {
    local p
    p="$(parse_errors)"
    if [[ -n "$p" ]]; then echo "$p"; else semantic_problems; fi
}

# Due items as "<local time> <id> <title>"; skipped when a file does not parse.
due_items() {
    [[ -z "$(parse_errors)" ]] || return 0
    local now id ts title
    now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    slurp todo | jq -r --arg now "$now" '
        .[] | select(.state == "open" and (.due | type) == "string" and .due <= $now)
        | [.due, .id, (.title | gsub("[\t\n]"; " "))] | @tsv' |
        sort |
        while IFS=$'\t' read -r ts id title; do
            echo "$(date -d "$ts" +%Y-%m-%dT%H:%M%:z) $id $title"
        done
}

case "$mode" in
check)
    out="$(problems)"
    [[ -z "$out" ]] && exit 0
    echo "$out"; exit 1
    ;;
due)
    if (( ! hook )); then due_items; exit 0; fi
    event="$(jq -r '.hook_event_name // empty' 2>/dev/null)"
    [[ -d "$store" ]] || exit 0
    d="$(due_items)" p="$(problems)"
    [[ -z "$d$p" ]] && exit 0
    msg="agent-agenda ($store) has items for the user's attention."
    [[ -n "$d" ]] && msg+=$'\nDue:\n'"$d"
    [[ -n "$p" ]] && msg+=$'\nStore problems (run scripts/check.sh):\n'"$p"
    msg+=$'\nTell the user about these in your first reply and ask before acting on them. Use the agent-agenda skill.'
    jq -n --arg e "${event:-SessionStart}" --arg c "$msg" \
        '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
    exit 0
    ;;
*)
    echo "usage: check.sh [check | due [--hook]]" >&2; exit 2
    ;;
esac
