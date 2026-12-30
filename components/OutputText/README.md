# OutputText

**Scope:** general, for any app.

A block of command output: `mono` on a quiet `subtle` ground, 12 inside, radius 8. macOS. In Swift: `OutputText(text: result.output)`, with `color: G.danger` for what a command wrote as an error.

**Provide:** the text as the command wrote it.

- Escape codes and control characters are removed (`DisplayText.clean`), a bare carriage return becomes a line break, and one line break at the end is dropped.
- The text wraps, can be selected and has no scroll view of its own: put a long output in one.
- It is not a terminal. Nothing is typed into it.
