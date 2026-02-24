# Dotfiles

## Symlinking entire directories

For example:

```bash
ln -s $REPO/dotfiles/claude/skills/*/ $DESTINATION/.claude/skills/
```


## Some gotchas I'm writing down here

When using emacs-eat and claude, ensure that `TERM` is correctly set;

This means ensure the following into your `settings.json`.

```
"PAGER": "cat",
"TERM": "xterm-256color",
```
