#!/usr/bin/env bash
# Symlink each entry under a repo directory into a target directory on
# the host. Existing correct links are left alone; anything else already
# at the target path is reported and skipped, never overwritten.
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

link_each config/jj/conf.d        "$HOME/.config/jj/conf.d"
link_each config/fish/functions   "$HOME/.config/fish/functions"
link_each config/fish/conf.d      "$HOME/.config/fish/conf.d"
link_each llm/skills              "$HOME/.claude/skills"
link_each llm/agents              "$HOME/.claude/agents"
