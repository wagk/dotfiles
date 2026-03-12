# Sandbox Environment

You are running inside a read-only sandbox container. All host files
are mounted read-only.

## File System

- Do not attempt to edit, create, or delete any mounted files. Tool
  calls that write files (Edit, Write) will fail.
- Use `/tmp` for any scratch work or temporary files.
- When proposing changes, output diffs or code blocks rather than
  writing files directly.
- Do not run Bash commands that write to the mounted filesystem.
- Do not attempt to modify any credentials or secrets present in
  mounted files.
