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
    printf '%s\n' "{\"topic\":\"a\",\"status\":\"active\",\"question\":\"q\",$u}" >"$d/entries.jsonl"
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
expect_problem dup-topic   entries.jsonl '., .'                                                     'duplicate topic.*a'
expect_problem bad-status  entries.jsonl '.status="paused"'                                         'bad status.*paused'
expect_problem log-no-session log.jsonl  '.session=""'                                             'log.*session'

# 2b. structurally wrong but parseable JSON must not crash jq into a silent pass
expect_problem non-object-arr todo.jsonl  'if .id=="a/nodue" then [1,2] else . end'                 'todo.jsonl.*not an object'
expect_problem non-object-str todo.jsonl  'if .id=="a/nodue" then "hello" else . end'               'todo.jsonl.*not an object'
expect_problem entries-num  entries.jsonl '42'                                                      'entries.jsonl.*not an object'
expect_problem log-arr      log.jsonl     '[]'                                                      'log.jsonl.*not an object'
expect_problem links-num    todo.jsonl    'if .id=="a/nodue" then .links=[1] else . end'             'a/nodue.*links'
expect_problem links-obj    todo.jsonl    'if .id=="a/nodue" then .links=[{}] else . end'            'a/nodue.*links'
expect_problem links-null   todo.jsonl    'if .id=="a/nodue" then .links=null else . end'            'a/nodue.*links'
expect_problem no-due-key   todo.jsonl    'if .id=="a/nodue" then del(.due) else . end'              'a/nodue.*missing due'
expect_problem no-question  entries.jsonl 'del(.question)'                                          'missing question'
expect_problem entry-no-by  entries.jsonl 'del(.updated_by)'                                        'missing updated_by'
expect_problem log-no-action log.jsonl    'del(.action)'                                            'log.*missing action'
expect_problem log-no-item  log.jsonl     'del(.item)'                                              'log.*missing item'
expect_problem log-bad-entry log.jsonl    '.entry="zzz"'                                            'log.*unknown entry.*zzz'

# 2c. store-level log records may have a null entry
d="$(mkstore log-null-entry)"
printf '%s\n' '{"ts":"2026-12-01T00:00:00Z","session":"s1","entry":null,"item":null,"action":"lock-break","text":"x"}' >>"$d/log.jsonl"
out="$(AGENT_AGENDA_DIR="$d" "$check" check 2>&1)"; rc=$?
[[ $rc -eq 0 ]] && ok "log: null entry allowed" || bad "log null entry (rc=$rc)" "$out"

# 2d. stale locks: reported by check and the hook; break-stale removes only stale ones
d="$(mkstore stale)"
: >"$d/old-session.lock"; touch -d '-11 minutes' "$d/old-session.lock"; : >"$d/fresh-session.lock"
out="$(AGENT_AGENDA_DIR="$d" "$check" check 2>&1)"; rc=$?
[[ $rc -eq 1 ]] && rg -q 'stale lock.*old-session' <<<"$out" && ! rg -q 'fresh-session' <<<"$out" \
    && ok "check: reports stale lock only" || bad "check stale (rc=$rc)" "$out"
out="$(echo '{}' | AGENT_AGENDA_DIR="$d" "$check" due --hook | jq -r .hookSpecificOutput.additionalContext 2>/dev/null)"
rg -q 'stale lock.*old-session' <<<"$out" && ok "hook: reports stale lock" || bad "hook stale" "$out"
out="$(AGENT_AGENDA_DIR="$d" "$check" break-stale 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == old-session && ! -e "$d/old-session.lock" && -e "$d/fresh-session.lock" ]] \
    && ok "break-stale: removes stale, prints session, keeps fresh" || bad "break-stale (rc=$rc)" "$out"
out="$(AGENT_AGENDA_DIR="$d" "$check" break-stale 2>&1)"; rc=$?
[[ $rc -eq 0 && -z "$out" ]] && ok "break-stale: idempotent" || bad "break-stale twice (rc=$rc)" "$out"

# 3. malformed line names the file
d="$(mkstore malformed)"; printf '{"id": broken\n' >>"$d/todo.jsonl"
out="$(AGENT_AGENDA_DIR="$d" "$check" check 2>&1)"; rc=$?
[[ $rc -eq 1 ]] && rg -q 'todo.jsonl.*parse error' <<<"$out" && ok "malformed line" || bad "malformed line (rc=$rc)" "$out"

# 4. due lists only open items with a past due
d="$(mkstore due)"
out="$(AGENT_AGENDA_DIR="$d" "$check" due 2>&1)"; rc=$?
if [[ $rc -eq 0 ]] && rg -q 'a/due' <<<"$out" && ! rg -q 'a/fut|a/done|a/gone|a/nodue' <<<"$out"; then
    ok "due: only open past items"; else bad "due (rc=$rc)" "$out"; fi

# 4b. due output: raw title (no @tsv escapes); a broken item does not hide later due items
d="$(mkstore due-raw)"
jq -c 'if .id=="a/due" then .title="C:\\dir" else . end' "$d/todo.jsonl" >"$d/t" && mv "$d/t" "$d/todo.jsonl"
printf '%s\n' '{"id":"a/notitle","entry":"a","state":"open","due":"2026-11-01T00:00:00Z","title":null,"links":[],"updated":"2026-12-01T00:00:00Z","updated_by":"s1"}' >>"$d/todo.jsonl"
out="$(AGENT_AGENDA_DIR="$d" "$check" due 2>&1)"
rg -qF 'a/due C:\dir' <<<"$out" && rg -q 'a/notitle' <<<"$out" && ok "due: raw title, null title does not abort" || bad "due raw/null title" "$out"

# 4c. plain `due` on an unparseable store fails loudly
d="$(mkstore due-broken)"; printf 'not json\n' >>"$d/todo.jsonl"
out="$(AGENT_AGENDA_DIR="$d" "$check" due 2>&1)"; rc=$?
[[ $rc -eq 1 ]] && rg -q 'parse error' <<<"$out" && ok "due: parse error -> rc 1" || bad "due parse error (rc=$rc)" "$out"

# 5. hook mode
d="$(mkstore hook-due)"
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
