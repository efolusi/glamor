# ProgressBar

**Scope:** general, for any app.

A 4-high capsule on the track colour (`surfaceTrack` in Swift), filled with its tone. Use it for how full something is (a group's protected share, disk use) or how far a transfer has got.

**Provide:** the value in percent and the tone: `ok` when complete or healthy, `warn` when nearly full, `accentEdge` while in progress (3:1 or more on the track; plain `accent` is not).

- Put the number next to it in `mono-s` or `caption`; the bar never stands alone.
- **VoiceOver** reads it as a progress indicator with its value ("60 percent").

- Motion: the fill moves to each new value over motion-progress (250 ms, linear), so it never jumps; the number beside it changes at once. Reduce Motion: the fill jumps. iPhone: none.
