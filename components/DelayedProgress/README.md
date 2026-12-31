# DelayedProgress

**Scope:** general, for any app.

The small system spinner that waits before it shows, so a quick answer never flashes one. The Mac and iPhone parts share the name and take different arguments.

| Platform | In Swift | What it draws |
|---|---|---|
| macOS | `DelayedProgress(isBusy: isSaving)` | The spinner alone, in a 16 square that stays when it is hidden, so what stands beside it never moves |
| iPhone and iPad | `DelayedProgress(text: "Reading the hosts…")` | A row with the spinner and the words, at least 20 high. Take the row away when the answer arrives |

**Provide:** on the Mac whether the work runs, and optionally `label`, the spinner's name for VoiceOver (the default is "Working" in the person's language). On iPhone and iPad the words.

- On the Mac, use **BusyLine** when words belong to the spinner. On iPhone and iPad, use **DelayedSpinner** at the end of a button's row.

- Motion: still busy → after delay-spinner (300 ms) the spinner shows; on the Mac it then stays at least hold-spinner (500 ms). Reduce Motion: the same waits. iPhone: no haptic.
