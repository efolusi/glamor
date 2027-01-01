# FailureLine

**Scope:** general, for any app.

One line that says a change or a check the person started did not happen: an icon and the words, both in `danger`, where they acted. iPhone and iPad. In Swift: `FailureLine(text: message)`.

**Provide:** what happened, in words. Control characters and terminal escape codes are taken out of it.

- The words wrap and are never cut.
- On the Mac, use **ErrorBanner**.
- **VoiceOver** can read the line, and the line does not announce itself, because it appears again each time it scrolls into view. The screen says the failure once, when it happens: `.resultFeedback(done:failed:failure:)` for an action (with the haptic), `.announcesFailure(_:)` for a read.
