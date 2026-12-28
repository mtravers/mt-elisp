# Extend (aka Claudisms) (aka claude-defun)

This is another one of those mt so-stupid-its-brilliant insights (or maybe just stupid).

New Elisp functionality to extend Elisp with Claude-generated code.

```elisp
(claude-extend (update-packages) "Update all packages currently in use via use-package")
```

expands to a `defun update-packages ()`. The body is written by Claude, persisted to
`claudisms.el`, and loaded into the running session — so it's a real, inspectable,
editable function afterwards, not a hidden runtime call.

## Notes

Obviously this idea could "extend" to any REPL. As a Big Idea this is like my
`/AskClaude` hack — extremely minor yet somehow strikes me as a radical
innovation.

A very minor thing compared to what Claude [Code] can do. But a slightly new approach to it.

Tried it on a few silly things. Remains to be seen if it is actually useful (next time I want emacs to do something new I guess)


## Design

### `claude-extend` macro

```elisp
(claude-extend SIGNATURE DESCRIPTION)
```

- `SIGNATURE` is `(name &rest arglist)`, exactly as it would appear after `defun` —
  e.g. `(update-packages)` or `(greet name &optional greeting)`.
- `DESCRIPTION` is a string describing what the function should do.

When the `(claude-extend ...)` form is evaluated:

1. `claudisms.el` (the accumulated-output file, see below) is loaded once per
   session, populating a registry of names `claude-extend` has already
   generated.
2. If `name` is already in that registry, `claude-extend` is a no-op — the
   cached definition (just loaded from `claudisms.el`) wins, and Claude isn't
   consulted.
3. If `name` is bound to something else entirely (not something
   `claude-extend` generated), it's an error — `claude-extend` won't silently
   shadow or skip a real function that happens to share the name.
4. Otherwise, right there, synchronously: it messages the minibuffer that
   it's asking Claude, shells out to the `claude` CLI in print mode with a
   prompt describing the signature and description, extracts the `defun`
   from the response, appends it to `claudisms.el`, `eval`s it into the
   current session, and messages that it's done.

Step 4 blocks on a network round-trip (a few seconds typically). That's an
accepted tradeoff for directness — `claude-extend` does what it says the
moment you evaluate it, no hidden first-call latency later. The messages
before/after make it clear what's taking the time.

This means the expensive part (an actual model call) only happens once ever,
the first time a given `claude-extend` form runs on a machine with no cached
definition — every subsequent evaluation (including on a future Emacs
restart, once `claudisms.el` has loaded) is instant.

### `claudisms.el`

A plain Elisp file living next to `claude-extend.el`, append-only in normal use.
Each generated function is preceded by a registration form recording the
signature and description it was generated from — a real sexp, not a comment,
so it doubles as the data `claude-extend-regenerate` and the registry load
from:

```elisp
(claudism--register 'update-packages '() "Update all packages currently in use via use-package")
(defun update-packages ()
  "Update all installed use-package packages."
  ...)
```

It's real source — read it, edit it, delete a function from it to force a
fresh generation, or hand-fix something the model got wrong. Nothing about
this is designed to be executed unread.

### Regeneration

`M-x claude-extend-regenerate` prompts (with completion) for a function name,
looks up its recorded signature/description from the registry, deletes the old
registration+definition from `claudisms.el`, and regenerates it. Useful after
editing the description, or if the model produced something bad.

### Prompt

The prompt sent to `claude -p` asks for exactly one `defun` form, nothing else —
no markdown fences, no explanation — with a short docstring. In practice the
model doesn't reliably honor "no fences/no commentary", so the response isn't
trusted to be clean: it's scanned for the first `(defun name ...)` sexp
regardless of what surrounds it. If none is found, generation fails loudly
rather than writing garbage to `claudisms.el`.

Tool use is disabled for the generation call (`--disallowed-tools`) — this is a
one-shot "write me a function from this description" request, not an agentic
session digging through the repo.

### Safety

This evals model-generated code into a live Emacs session with your full
privileges. That's inherent to the idea, not a bug to fix. The mitigations are:
the code lands in a normal, `git`-tracked, human-readable file rather than
running invisibly; generation only happens once per function (no silent
re-generation/re-eval on every startup); and regeneration is an explicit,
manual command.


