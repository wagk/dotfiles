#!/usr/bin/env bash
# [SLOP] written by Claude (AI).
# Regression tests for scripts/check.sh. Builds throwaway stores under
# $TMPDIR (or ~/tmp) and never touches the real store.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
check="$here/../scripts/check.sh"
root="$(mktemp -d "${TMPDIR:-$HOME/tmp}/agent-agenda-test.XXXXXX")"
trap 'rm -rf "$root"' EXIT
fail=0 n=0

ok()  { n=$((n + 1)); echo "ok   $1"; }
bad() { n=$((n + 1)); fail=$((fail + 1)); echo "FAIL $1"; [[ -n "${2:-}" ]] && printf '     %s\n' "$2"; }

# A valid store: one entry, items covering every due case, linked both ways.
mkstore() {
    local d="$root/$1"
    mkdir -p "$d/a"
    local u='"updated":"2026-12-01T00:00:00Z","updated_by":"s1"'
    printf '%s\n' "{\"slug\":\"a\",\"status\":\"active\",\"question\":\"q\",$u}" >"$d/entries.jsonl"
    printf '%s\n' \
        "{\"id\":\"a/due\",\"entry\":\"a\",\"state\":\"open\",\"due\":\"2026-12-01T01:00:00Z\",\"title\":\"past, with \\\"quotes\\\"\",\"links\":[\"a/fut\"],$u}" \
        "{\"id\":\"a/fut\",\"entry\":\"a\",\"state\":\"open\",\"due\":\"2099-01-01T00:00:00Z\",\"title\":\"future\",\"links\":[\"a/due\"],$u}" \
        "{\"id\":\"a/done\",\"entry\":\"a\",\"state\":\"done\",\"due\":\"2026-12-01T01:00:00Z\",\"title\":\"done past\",\"links\":[],$u}" \
        "{\"id\":\"a/gone\",\"entry\":\"a\",\"state\":\"cancelled\",\"due\":\"2026-12-01T01:00:00Z\",\"title\":\"cancelled past\",\"links\":[],$u}" \
        "{\"id\":\"a/nodue\",\"entry\":\"a\",\"state\":\"open\",\"due\":null,\"title\":\"no due\",\"links\":[],$u,\"extra\":\"unknown fields allowed\"}" \
        >"$d/todo.jsonl"
    printf '%s\n' '{"ts":"2026-12-01T00:00:00Z","session":"s1","entry":"a","item":null,"action":"create","text":"x"}' >"$d/log.jsonl"
    echo "$d"
}

# Run `check.sh check` on a store mutated by a jq filter on one file; expect rc 1 and a message.
expect_problem() {
    local name="$1" file="$2" filter="$3" pattern="$4" d out rc
    d="$(mkstore "$name")"
    jq -c "$filter" "$d/$file" >"$d/$file.new" && mv "$d/$file.new" "$d/$file"
    out="$(AGENT_AGENDA_DIR="$d" "$check" check 2>&1)"; rc=$?
    if [[ $rc -eq 1 ]] && rg -q -- "$pattern" <<<"$out"; then ok "$name"; else bad "$name (rc=$rc)" "$out"; fi
}

# 1. valid store
d="$(mkstore valid)"
out="$(AGENT_AGENDA_DIR="$d" "$check" check 2>&1)"; rc=$?
[[ $rc -eq 0 && -z "$out" ]] && ok "valid store: rc 0, no output" || bad "valid store (rc=$rc)" "$out"

# 2. one problem each
expect_problem dup-id      todo.jsonl    'if .id=="a/fut" then .id="a/due" else . end'              'duplicate id.*a/due'
expect_problem unresolved  todo.jsonl    'if .id=="a/nodue" then .links=["a/missing"] else . end'  'unresolved link.*a/missing'
expect_problem backlink    todo.jsonl    'if .id=="a/fut" then .links=[] else . end'                 'missing backlink'
expect_problem bad-state   todo.jsonl    'if .id=="a/nodue" then .state="wip" else . end'            'bad state.*wip'
expect_problem bad-id      todo.jsonl    'if .id=="a/nodue" then .id="A_b" else . end'               'bad id.*A_b'
expect_problem due-no-secs todo.jsonl    'if .id=="a/fut" then .due="2099-01-01T00:00Z" else . end'   'bad timestamp.*2099-01-01T00:00Z'
expect_problem due-offset  todo.jsonl    'if .id=="a/fut" then .due="2099-01-01T08:00:00+08:00" else . end' 'bad timestamp'
expect_problem due-feb-30  todo.jsonl    'if .id=="a/fut" then .due="2099-02-30T00:00:00Z" else . end' 'bad timestamp.*2099-02-30'
expect_problem unknown-entry todo.jsonl  'if .id=="a/nodue" then .entry="zzz" else . end'            'unknown entry.*zzz'
expect_problem dup-slug    entries.jsonl '., .'                                                     'duplicate slug.*a'
expect_problem bad-status  entries.jsonl '.status="paused"'                                         'bad status.*paused'
expect_problem log-no-session log.jsonl  '.session=""'                                             'log.*session'

# 3. malformed line names the file
d="$(mkstore malformed)"; printf '{"id": broken\n' >>"$d/todo.jsonl"
out="$(AGENT_AGENDA_DIR="$d" "$check" check 2>&1)"; rc=$?
[[ $rc -eq 1 ]] && rg -q 'todo.jsonl.*parse error' <<<"$out" && ok "malformed line" || bad "malformed line (rc=$rc)" "$out"

# 4. due lists only open items with a past due
d="$(mkstore due)"
out="$(AGENT_AGENDA_DIR="$d" "$check" due 2>&1)"; rc=$?
if [[ $rc -eq 0 ]] && rg -q 'a/due' <<<"$out" && ! rg -q 'a/fut|a/done|a/gone|a/nodue' <<<"$out"; then
    ok "due: only open past items"; else bad "due (rc=$rc)" "$out"; fi

# 5. hook mode
out="$(: | AGENT_AGENDA_DIR="$d" "$check" due --hook)"
ev="$(jq -r .hookSpecificOutput.hookEventName <<<"$out" 2>/dev/null)"
ctx="$(jq -r .hookSpecificOutput.additionalContext <<<"$out" 2>/dev/null)"
[[ "$ev" == SessionStart ]] && rg -q 'a/due' <<<"$ctx" && ok "hook: empty stdin -> SessionStart, lists due" || bad "hook due" "$out"

out="$(echo '{}' | AGENT_AGENDA_DIR="$root/nonexistent" "$check" due --hook)"; rc=$?
[[ $rc -eq 0 && -z "$out" ]] && ok "hook: missing store silent" || bad "hook missing store (rc=$rc)" "$out"

d="$(mkstore hook-quiet)"; jq -c 'if .id=="a/due" then .due="2099-01-01T00:00:00Z" else . end' "$d/todo.jsonl" >"$d/t" && mv "$d/t" "$d/todo.jsonl"
out="$(echo '{}' | AGENT_AGENDA_DIR="$d" "$check" due --hook)"; rc=$?
[[ $rc -eq 0 && -z "$out" ]] && ok "hook: nothing due silent" || bad "hook nothing due (rc=$rc)" "$out"

d="$(mkstore hook-broken)"; printf 'not json\n' >>"$d/todo.jsonl"
out="$(echo '{"hook_event_name":"SessionStart"}' | AGENT_AGENDA_DIR="$d" "$check" due --hook)"
rg -q 'todo.jsonl.*parse error' <<<"$(jq -r .hookSpecificOutput.additionalContext <<<"$out" 2>/dev/null)" \
    && ok "hook: malformed file reported" || bad "hook malformed" "$out"

echo "$((n - fail))/$n passed"
[[ $fail -eq 0 ]]
