#!/usr/bin/env bash
# Symlink each entry under a repo directory into a target directory on
# the host. Existing correct links are left alone; anything else already
# at the target path is reported and skipped, never overwritten. The one
# exception is ~/.claude/settings.json, into which missing hook entries
# are merged (see merge_hooks).
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

link_each() {
    local src_dir="$repo/$1" dst_dir="$2"
    mkdir -p "$dst_dir"
    for src in "$src_dir"/*; do
        [[ -e "$src" ]] || continue
        local dst="$dst_dir/$(basename "$src")"
        if [[ -L "$dst" && "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]]; then
            continue
        elif [[ -e "$dst" || -L "$dst" ]]; then
            echo "skip: $dst exists" >&2
        else
            ln -s "$src" "$dst"
            echo "link: $dst -> $src"
        fi
    done
}

# settings.json holds machine-local state, so it cannot be a symlink.
# Instead append each hook entry from the repo that is not already
# registered (by equal matcher and hooks); everything else is untouched.
# Append-only: changing an entry in the repo adds a second entry rather
# than replacing the old one, which must then be removed by hand.
merge_hooks() {
    local src="$repo/$1" dst="$2"
    if ! command -v jq >/dev/null; then
        echo "skip: jq not found, hooks not merged into $dst" >&2
        return
    fi
    # mv would replace a symlink with a regular file.
    if [[ -L "$dst" ]]; then
        echo "skip: $dst is a symlink, hooks not merged" >&2
        return
    fi
    mkdir -p "$(dirname "$dst")"
    [[ -e "$dst" ]] || { echo '{}' >"$dst" && chmod 600 "$dst"; }
    local tmp
    tmp="$(mktemp "$dst.XXXXXX")"
    # Copy mode onto tmp so mv keeps it; chmod --reference is GNU-only.
    cp -p "$dst" "$tmp"
    jq --slurpfile new "$src" '
        reduce ($new[0] | to_entries[]) as $e (.;
            reduce $e.value[] as $entry (.;
                if any(.hooks[$e.key][]?; .matcher == $entry.matcher and .hooks == $entry.hooks)
                then .
                else .hooks[$e.key] += [$entry]
                end))' "$dst" >"$tmp" || { rm -f "$tmp"; echo "skip: could not merge hooks into $dst (jq error above)" >&2; return 1; }
    if cmp -s "$tmp" <(jq . "$dst"); then
        rm -f "$tmp"
    else
        mv "$tmp" "$dst"
        echo "merge: $dst <- $src"
    fi
}

link_each config/jj/conf.d        "$HOME/.config/jj/conf.d"
link_each config/fish/functions   "$HOME/.config/fish/functions"
link_each config/fish/conf.d      "$HOME/.config/fish/conf.d"
link_each llm/skills              "$HOME/.claude/skills"
link_each llm/agents              "$HOME/.claude/agents"
merge_hooks llm/hooks.json        "$HOME/.claude/settings.json"
