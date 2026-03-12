# Claude Sandbox Container Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use executing-plans to implement this plan task-by-task.

**Goal:** A Docker container that gives Claude read-only access to the host home directory for safe code inspection.

**Architecture:** Bind-mount `$HOME` as read-only at its original path. The container user gets a separate writable home (`/home/sandbox`) for Claude's own config, cache, and scratch files. A container-specific CLAUDE.md instructs Claude about the sandbox constraints. A run script (`claude-box.sh`) parses `--workdir`, builds the image if needed, and forwards all other args to `claude`.

**Tech Stack:** Docker, Bash, Node.js (placeholder base image)

---

### Task 1: Container-specific CLAUDE.md

**Files:**
- Create: `claude/container/CLAUDE.md`

**Step 1: Write the CLAUDE.md**

This file is copied into the container image at `/home/sandbox/.claude/CLAUDE.md`.
It must inform Claude of the sandbox constraints:

- All host files are mounted read-only. Do not attempt to edit, create, or delete files.
- Use `/tmp` for any scratch work or temporary files.
- Output diffs or code blocks when you want to show changes, rather than writing files.
- Database credentials in mounted scripts are read-only. Do not attempt to modify connection strings or credentials.
- Tool calls that write files (Edit, Write) will fail. Use read-only tools: Read, Glob, Grep, Bash (read-only commands).

**Step 2: Commit**

```bash
jj new -m "[SLOP] Add container-specific CLAUDE.md for sandbox"
```

---

### Task 2: Dockerfile

**Files:**
- Create: `claude/container/Dockerfile`

**Step 1: Write the Dockerfile**

```dockerfile
# --- Base image (placeholder — swap for your environment) ----------
FROM node:22-slim
# Install additional dependencies here as needed.
# -------------------------------------------------------------------

# Install Claude Code globally
RUN npm install -g @anthropic-ai/claude-code

# Create non-root sandbox user with a writable home
RUN useradd -m -s /bin/bash sandbox

# Set up Claude config directory and copy sandbox instructions
RUN mkdir -p /home/sandbox/.claude
COPY CLAUDE.md /home/sandbox/.claude/CLAUDE.md
RUN chown -R sandbox:sandbox /home/sandbox

USER sandbox
ENV HOME=/home/sandbox

ENTRYPOINT ["claude"]
```

Key decisions:
- `ENTRYPOINT ["claude"]` so the run script can append args directly.
- The sandbox user's HOME is `/home/sandbox`, separate from the
  read-only host home mount.
- The host home will be mounted at its original path (e.g.,
  `/home/pangt`) read-only by the run script.

**Step 2: Verify the image builds**

Run: `docker build -t claude-sandbox claude/container/`
Expected: Successful build, no errors.

**Step 3: Commit**

```bash
jj new -m "[SLOP] Add Dockerfile for claude sandbox container"
```

---

### Task 3: Run script (`claude-box.sh`)

**Files:**
- Create: `claude/container/claude-box.sh`

**Step 1: Write the run script**

```bash
#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="claude-sandbox"
WORKDIR="$PWD"

# Parse --workdir flag, pass everything else through to claude.
args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --workdir)
            WORKDIR="$2"
            shift 2
            ;;
        *)
            args+=("$1")
            shift
            ;;
    esac
done

# Build image if it doesn't exist.
if ! docker image inspect "$IMAGE_NAME" &>/dev/null; then
    echo "Building $IMAGE_NAME image..."
    docker build -t "$IMAGE_NAME" "$(dirname "$0")"
fi

exec docker run \
    -it --rm \
    -v "$HOME":"$HOME":ro \
    -e ANTHROPIC_API_KEY \
    --workdir "$WORKDIR" \
    "$IMAGE_NAME" \
    "${args[@]}"
```

Key decisions:
- `exec` replaces the shell process so signals propagate correctly.
- `--workdir` sets the container CWD to the project directory
  (which is readable via the ro home mount).
- `ANTHROPIC_API_KEY` is passed through without a value, so Docker
  reads it from the host environment.
- Image auto-builds on first run.

**Step 2: Make executable**

Run: `chmod +x claude/container/claude-box.sh`

**Step 3: Smoke test**

Run: `claude/container/claude-box.sh --version`
Expected: Prints Claude Code version number.

**Step 4: Commit**

```bash
jj new -m "[SLOP] Add claude-box.sh run script for sandbox container"
```

---

### Task 4: Verify read-only guarantee

**Step 1: Test that writes to the host mount fail**

Run inside the container:
```bash
docker run --rm \
    -v "$HOME":"$HOME":ro \
    claude-sandbox \
    --print "try to create a file at $HOME/test-write-should-fail"
```

Or manually:
```bash
docker run --rm -v "$HOME":"$HOME":ro claude-sandbox \
    -p "Run: touch $HOME/test-write-should-fail && echo FAIL || echo PASS"
```

Expected: The write fails, confirming the read-only mount works.

**Step 2: Test that /tmp is writable**

```bash
docker run --rm -v "$HOME":"$HOME":ro claude-sandbox \
    -p "Run: echo hello > /tmp/test && cat /tmp/test"
```

Expected: Prints "hello".

**Step 3: Test that the host home is readable**

```bash
docker run --rm -v "$HOME":"$HOME":ro --workdir "$HOME" claude-sandbox \
    -p "List the files in the current directory"
```

Expected: Lists the user's home directory contents.
