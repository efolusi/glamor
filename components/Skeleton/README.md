# Skeleton

**Scope:** general, for any app.

A placeholder bar while a list loads: a `subtle` shape, `radius-4`, with a shimmer band sweeping across it. Heights follow the text it stands for: 12 for a line of `caption`, 16 for `body`, and the tile size for a tile.

**Provide:** a width and a height.

- Put it inside `DelayedLoading(isBusy:) { … }`, which shows its content only after the first 300 ms and then for at least 500. With `reservesSpace: true` the room stays while the content is hidden.
- Show skeletons only for the first load of a list; a refresh keeps the old rows and dims the refresh button.

- Motion: a band of the border colour sweeps over the bar in the reading direction (left to right in English, right to left in Arabic or Hebrew), linearly, darker than the bar in light and lighter in dark, one turn per `dur-loop-slow` (1.6 s, `G.Motion.skeletonPeriod`). It shows only after delay-spinner (300 ms), then for at least hold-spinner (500 ms), so a fast load shows nothing: Hosts, Connections, Jobs, the Keychain's two lists and Port Forwarding all wait this way. Reduce Motion: nothing travels; the bar pulses its opacity in place, down to half and back over the same 1.6 s, and is never still. A skeleton in a window that cannot be seen pauses.
- This card moves as the Swift `Skeleton` (macOS) and the rows of **ListSkeleton** (iOS) do, with the browser's reduced-motion setting in place of Reduce Motion.
