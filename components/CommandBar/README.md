# CommandBar

**Scope:** general, for any app.

A single rounded input line with a prompt and a run button, as in a terminal, with options underneath. Not in the Swift package yet: an app draws it with its own view, from Glamor's parts and `G` tokens.

**Provide:** a placeholder with an example, a binding, the running state, a run action, an optional stop action, and options as checkboxes.

- The prompt `chevron.right` is `accentFg`. The run button is `accentFg` with text and `text3` when empty. ⌘↩ runs.
- While running, show a small spinner and a ghost **Stop** in place of the run button.
- Each option checkbox has a `.help` that says what it changes ("Show what would run, changing nothing.").
