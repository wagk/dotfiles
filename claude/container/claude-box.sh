#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="claude-sandbox"
WORKDIR="$PWD"

# Parse --workdir flag, pass everything else through to claude.
args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --workdir)
            if [[ $# -lt 2 ]]; then
                echo "error: --workdir requires an argument" >&2
                exit 1
            fi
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
    ${args[@]+"${args[@]}"}
