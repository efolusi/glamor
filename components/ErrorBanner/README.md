# ErrorBanner

**Scope:** general, for any app.

A danger **Banner** with a title and an optional hint: what did not happen, then what to do about it. macOS. In Swift: `ErrorBanner(title: "Not saved", hint: "The server did not answer. Try again.")`.

**Provide:** the title, one sentence, and the hint, or `nil` when there is nothing to add.

- Put it where the action was: above a form's buttons, or in the `status` of a `SheetLayout`, which keeps it in view.
- Escape codes and control characters in either text are removed, so an error from a server can be passed as it came.
- For an error with buttons, use `Banner(kind: .danger, title:detail:actions:)`.
- **VoiceOver** reads "Error" before the title.
