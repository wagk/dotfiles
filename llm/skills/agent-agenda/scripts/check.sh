#!/usr/bin/env bash
# [SLOP] written by Claude (AI).
# Validate the agent-agenda store and list due items. Needs only bash,
# coreutils (GNU date) and jq, so it runs wherever the hook runs.
#
#   check.sh [check]      print problems, one per line; exit 1 if any
#   check.sh due          print open items whose due time has passed
#   check.sh due --hook   SessionStart hook: JSON context if anything is
#                         due or broken, else nothing; always exit 0
#   check.sh break-stale  remove locks older than 10 min; print their sessions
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
# Every rule guards its types: a jq runtime error would abort the whole
# program, and a crash must never read as "no problems".
semantic_problems() {
    jq -nr --argjson e0 "$(slurp entries)" --argjson t0 "$(slurp todo)" --argjson l0 "$(slurp log)" '
      def ts_ok: type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
                 # round-trip: strptime normalizes 02-30 to 03-02 instead of failing
                 and ((try (fromdateiso8601 | todate) catch null) == .);
      def str: type == "string" and . != "";
      def word: "^[a-z0-9-]+$";
      def non_objects($f): to_entries[] | select(.value | type != "object") | "\($f): line \(.key + 1): not an object";
      def objects_only: map(select(type == "object"));
      ($e0 | objects_only) as $e | ($t0 | objects_only) as $t | ($l0 | objects_only) as $l
      | ($e | map(.topic)) as $topics
      | ($t | INDEX(.id | tostring)) as $by
      | (
          ($e0 | non_objects("entries.jsonl")), ($t0 | non_objects("todo.jsonl")), ($l0 | non_objects("log.jsonl")),
          ($e | group_by(.topic | tostring)[] | select(length > 1) | "entries.jsonl: duplicate topic: \(.[0].topic)"),
          ($e[] | .topic as $s
            | (select(($s | type) != "string" or ($s | test(word) | not)) | "entries.jsonl: bad topic: \($s)"),
              (select(.status | IN("active", "waiting-for-data", "blocked", "closed") | not) | "entries.jsonl: \($s): bad status: \(.status)"),
              (select(.question | str | not) | "entries.jsonl: \($s): missing question"),
              (select(.updated | ts_ok | not) | "entries.jsonl: \($s): bad timestamp in updated: \(.updated)"),
              (select(.updated_by | str | not) | "entries.jsonl: \($s): missing updated_by")),
          ($t | group_by(.id | tostring)[] | select(length > 1) | "todo.jsonl: duplicate id: \(.[0].id)"),
          ($t[] | .id as $i
            | (select(($i | type) != "string" or ($i | test("^[a-z0-9-]+/[a-z0-9-]+$") | not)) | "todo.jsonl: bad id: \($i)"),
              (select(.state | IN("open", "done", "cancelled") | not) | "todo.jsonl: \($i): bad state: \(.state)"),
              (select(.entry | IN($topics[]) | not) | "todo.jsonl: \($i): unknown entry: \(.entry)"),
              (select(has("due") | not) | "todo.jsonl: \($i): missing due (use null for none)"),
              (select(.due != null and (.due | ts_ok | not)) | "todo.jsonl: \($i): bad timestamp in due: \(.due)"),
              (select(.updated | ts_ok | not) | "todo.jsonl: \($i): bad timestamp in updated: \(.updated)"),
              (select(.title | str | not) | "todo.jsonl: \($i): missing title"),
              (select(.updated_by | str | not) | "todo.jsonl: \($i): missing updated_by"),
              (if (.links | type) != "array" then "todo.jsonl: \($i): links is not an array"
               else .links[] | . as $j
                 | if ($j | type) != "string" then "todo.jsonl: \($i): links has a non-string: \($j | tojson)"
                   elif $by[$j] == null then "todo.jsonl: \($i): unresolved link: \($j)"
                   elif ($by[$j].links | if type == "array" then any(.[]; . == $i) else false end | not)
                     then "todo.jsonl: \($i) -> \($j): missing backlink"
                   else empty end
               end)),
          ($l0 | to_entries[] | select(.value | type == "object") | (.key + 1) as $n | .value
            | (select(.ts | ts_ok | not) | "log.jsonl: line \($n): bad timestamp in ts: \(.ts)"),
              (select(.session | str | not) | "log.jsonl: line \($n): missing session"),
              # null entry = store-level record (e.g. lock-break)
              (select(.entry != null and (.entry | str | not)) | "log.jsonl: line \($n): missing entry (use null for store-level)"),
              (select((.entry | str) and (.entry | IN($topics[]) | not)) | "log.jsonl: line \($n): unknown entry: \(.entry)"),
              (select((has("item") | not) or (.item != null and (.item | str | not))) | "log.jsonl: line \($n): missing item (use null for none)"),
              (select(.action | str | not) | "log.jsonl: line \($n): missing action"),
              (select(.text | str | not) | "log.jsonl: line \($n): missing text"))
        )'
}

# Locks older than this are taken to be left by an interrupted session.
# The editing protocol holds a lock for seconds, so 10 min is generous.
STALE_MIN=10
stale_locks() {
    [[ -d "$store" ]] || return 0
    find "$store" -maxdepth 1 -name '*.lock' -mmin +"$STALE_MIN" -printf '%f\n' | sed 's/\.lock$//' | sort
}

problems() {
    local p rc s
    while IFS= read -r s; do
        [[ -n "$s" ]] && echo "stale lock: $s.lock (older than $STALE_MIN min; run check.sh break-stale)"
    done < <(stale_locks)
    p="$(parse_errors)"
    if [[ -n "$p" ]]; then echo "$p"; return; fi
    p="$(semantic_problems 2>&1)"; rc=$?
    [[ -n "$p" ]] && echo "$p"
    (( rc == 0 )) || echo "check.sh: jq failed (rc $rc); treat the store as broken"
}

# Due items as "<local time> <id> <title>". Raw output (not @tsv) so titles
# print as written; any non-string title is shown as "?" and reported by check.
due_items() {
    local now ts id title
    now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    slurp todo | jq -r --arg now "$now" '
        .[] | select(type == "object" and .state == "open" and (.due | type) == "string" and .due <= $now)
        | "\(.due)\t\(.id)\t\(.title | if type == "string" then gsub("[\t\n\r]"; " ") else "?" end)"' |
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
    if (( ! hook )); then
        p="$(parse_errors)"
        if [[ -n "$p" ]]; then echo "$p" >&2; exit 1; fi
        due_items; exit 0
    fi
    event="$(jq -r '.hook_event_name // empty' 2>/dev/null)"
    [[ -d "$store" ]] || exit 0
    p="$(problems)" d=""
    [[ -z "$(parse_errors)" ]] && d="$(due_items)"
    [[ -z "$d$p" ]] && exit 0
    msg="agent-agenda ($store) has items for the user's attention."
    [[ -n "$d" ]] && msg+=$'\nDue:\n'"$d"
    [[ -n "$p" ]] && msg+=$'\nStore problems (run scripts/check.sh):\n'"$p"
    msg+=$'\nTell the user about these in your first reply and ask before acting on them. Use the agent-agenda skill.'
    jq -n --arg e "${event:-SessionStart}" --arg c "$msg" \
        '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
    exit 0
    ;;
break-stale)
    # Prints the session id of each lock removed, so the caller can log
    # a lock-break record. rm -f: two sessions breaking the same lock is fine.
    while IFS= read -r s; do
        [[ -n "$s" ]] || continue
        rm -f -- "$store/$s.lock" && echo "$s"
    done < <(stale_locks)
    exit 0
    ;;
*)
    echo "usage: check.sh [check | due [--hook] | break-stale]" >&2; exit 2
    ;;
esac
