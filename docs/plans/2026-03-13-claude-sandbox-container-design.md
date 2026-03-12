# Claude Sandbox Container Design

## Goal

A Docker container that mounts the user's home directory as read-only,
allowing Claude to inspect code and scripts without being able to
modify anything on the host. All writes are ephemeral within the
container. The primary use case is safely querying codebases that
contain database credentials — the read-only mount guarantees Claude
cannot modify scripts to escalate DB access.

## Threat Model

- Claude must not modify any host files.
- Database credentials in mounted scripts are read-only at the DB
  level. The container prevents Claude from modifying those scripts
  to swap in writable credentials.
- Network access is allowed (Anthropic API, database connections).
- Writes inside the container are acceptable — they are ephemeral.

## Approach

Read-only bind mount of home directory. The container's own filesystem
remains writable for scratch work. No `--read-only` container flag,
since the threat is host modification, not container-internal writes.

## Files

```
claude/container/
  Dockerfile          # Sandbox image (node:22-slim placeholder base)
  claude-box.sh       # Run script, forwards args to claude
  CLAUDE.md           # Container-specific instructions for Claude
```

## Dockerfile

- Placeholder base image (`node:22-slim`), clearly marked for swapping.
- Installs Claude Code via npm.
- Creates non-root user.
- Copies container-specific CLAUDE.md.

## Run Script (`claude-box.sh`)

```
claude-box.sh [--workdir /path/to/project] [... claude args ...]
```

- `--workdir` is the only custom flag (defaults to `$PWD`).
- Builds the image if not already built.
- Runs `docker run` with:
  - `-v $HOME:$HOME:ro` (read-only home)
  - `--workdir $workdir`
  - `-e ANTHROPIC_API_KEY` passthrough
  - `-it --rm` (interactive, disposable)
  - All remaining args forwarded to `claude`.

## Container CLAUDE.md

Instructs Claude that it is in a read-only sandbox: no file writes
to host, use `/tmp` for scratch, output diffs instead of editing
files, do not modify credentials or connection strings.

## Out of Scope

- Network restrictions
- docker-compose
- Persistent volumes
- User namespace remapping
