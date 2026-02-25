---
name: emacsclient
description: Used when working with emacs-lisp and/or the state of emacs through the emacsclient
---

# Evaluating elisp

You can directly evaluate elisp in the emacsclient runtime by running
the following in the CLI:

```
emacsclient --eval "(your-elisp-here)"
```

This means that with care you can directly inspect and modify the
user's emacs environment.

Some things to be cautious about:

You must never perform anything destructive to the user environment.
Careless Elisp can easily and accidentally transform the emacs runtime
into an inconsistent state and ruin the user's workflow, which you
**MUST NEVER DO**. However, being able to directly read (and maybe
write) to the user's elisp runtime means you are significantly better
equipped to help debug and assist the user with whatever he needs,
which is something desirable.

Take immense amounts of care.
