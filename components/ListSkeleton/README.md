# ListSkeleton

**Scope:** general, for any app.

The list a phone or tablet shows while the real one loads: rows of a 32 tile and two lines, under the words that say what is read. iOS. In Swift: `ListSkeleton(text: "Reading the hosts…")`.

**Provide:** the words, and optionally how many `rows` (4).

- Show it for the first load only; a refresh keeps the old rows.
- The lines are as wide and as high as text in the person's size, so the list does not jump when the rows arrive.
- On the Mac, build the rows from **Skeleton** inside `DelayedLoading`.

- Motion: still loading → after delay-spinner (300 ms), the same band as **Skeleton** sweeps over each shape in the reading direction, one turn per dur-loop-slow (1.6 s). Reduce Motion: nothing travels; the shapes pulse in place. iPhone: no haptic.
- **VoiceOver** reads the words once and skips the rows.
- This card moves as the app does, with the browser's reduced-motion setting in place of Reduce Motion.
