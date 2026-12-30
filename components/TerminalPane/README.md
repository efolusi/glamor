# TerminalPane

**Scope:** komando only. This card draws one screen or kind of data of komando, the first app built on Glamor. Another app may copy the pattern, not the words.

komando's text output on a quiet, terminal-like surface. A bar above the output shows whether it is still running or how it ended. Not in the Swift package yet. For a short block of output inside a page, the package has `OutputText(text:)`.

**Provide:** the run (its label, running state, result or failure) and a placeholder ("Output appears here.").

- While running, the bar shows a spinner, "Running uptime…" and a ghost **Stop**. On a failed exit it shows "Exit 1 · general error" in `warn` with `exclamationmark.triangle.fill`.
- Output is `mono` in `text`, selectable, scrolls both ways and never wraps.
- Fill and stroke share `radius-8`; the status bar on top is 32 high.
