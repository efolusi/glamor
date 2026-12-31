# ProgressBar

**Scope:** general, for any app.

A 4-high capsule on the track colour (`surfaceTrack` in Swift), filled with its tone. Use it for how full something is (a group's protected share, disk use) or how far a transfer has got.

**Provide:** the value in percent and the tone: `ok` when complete or healthy, `warn` when nearly full, `accentEdge` while in progress (3:1 or more on the track; plain `accent` is not).

- Put the number next to it in `mono-s` or `caption`; the bar never stands alone.
- **VoiceOver** gets the system's progress indicator with its value from 0 to 1, and says it as a percentage in its own language.

- Motion: the fill moves to each new value over motion-progress (250 ms, linear), so it never jumps; the number beside it changes at once. Reduce Motion: the fill jumps. iPhone: none.
