#!/usr/bin/env bash
# [SLOP] written by Claude (AI).
# Claude Code SessionStart hook: surface agent-agenda items that are due, and
# store problems, so a session started on/after a due date resumes the work.
exec "$(dirname "$(readlink -f "$0")")/../scripts/check.sh" due --hook
