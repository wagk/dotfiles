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


## Bashisms

```bash
export PROMPT_DIRTRIM=3
export PS1='\[\e[32m\]\u\[\e[0m\]@\[\e[36m\]\H\[\e[0m\]:\[\e[34m\]\w\[\e[0m\]\$ '
```


## cargo skim

```bash
export SKIM_DEFAULT_OPTIONS="--bind 'alt-j:down,alt-k:up' --color bw"
```
