# DelayedSpinner

**Scope:** general, for any app.

The spinner at the end of a button's row while its action runs. iPhone and iPad. In Swift: `DelayedSpinner(isBusy: isRefreshing)`.

**Provide:** whether the work runs.

- Its place is kept while it is hidden, so the button's label never moves.
- VoiceOver skips it while it is hidden.
- On the Mac, use **DelayedProgress**.

- Motion: still busy → after delay-spinner (300 ms) the system's spinner shows, then stays at least hold-spinner (500 ms). Reduce Motion: the same waits. iPhone: no haptic.
