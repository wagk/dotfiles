---
name: rust
description: |
    General instructions for feature development, maintenance, and working on projects written in
    the Rust programming language.
compatibility: Requires `rustup`, and `cargo` to be present.
---

## Early validation

When checking your work in a Rust project, always run `cargo check --all-features`
first to ensure that there is no syntax errors.

Additionally, strongly prefer to run cargo commands with `--all-targets`, so that the tests, too,
are also checked.

# Testing

## Using `nextest`

If `cargo-nextest` is present and installed, **DO NOT** run tests using `cargo test`, but instead
run it with `cargo nextest`:

```
# DO NOT DO THIS
cargo test
```

```
# INSTEAD DO THIS
cargo nextest run
```
