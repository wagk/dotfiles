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
