# MotionSpec

**Scope:** general, for any app. Examples in this card come from komando, the first app built on Glamor; the part does not depend on them.

How an app built on Glamor moves, and when it doesn't. In Swift: the `G.Motion` tokens, applied with `.gAnimation(_:value:)` and `.gTransition(_:)`. Motion only explains a change: *what changed*, *where it went*, or *that it is still working* (decided 2026-11-15; design/README.md › Motion has the ten rules). The cards are still pictures, so this card shows each token live, with **Replay**, and draws the start and end frames the app's gallery draws.

**Tokens** (tokens.json › motion, `G.Motion` in `Sources/Glamor/Motion/Motion.swift`, the same on both platforms):

| Token | Value | Swift | Use |
|---|---|---|---|
| `motion-fast` | 120 ms, ease-out | `G.Motion.fast` | Symbol replace, the copied check, the drop ring, the lock cover; also the Reduce Motion fade |
| `motion-base` | 200 ms, spring, bounce 0 | `G.Motion.base` | A notice, banner or approval card arriving or leaving |
| `motion-slow` | 250 ms, spring, bounce 0 | `G.Motion.slow` | A panel: the agent drawer, the transfer queue folding |
| `motion-modal` | 400 ms, spring, bounce 0 | `G.Motion.modal` | A modal or a full-size panel arriving. The one long move |
| `motion-progress` | 250 ms, linear | `G.Motion.progress` | A progress bar moving to its value |
| `motion-shift` | 8 | `G.Motion.shift` | How far an arriving thing travels |
| `motion-shift-xl` | 32 | `G.Motion.shiftXl` | A long travel: a page or a side panel arriving |
| `motion-enter-scale-sm` | 0.97 | `G.Motion.enterScaleSm` | The scale a tooltip or a dropdown arrives from; 1 with Reduce Motion |
| `motion-enter-scale-lg` | 0.98 | `G.Motion.enterScaleLg` | The scale a modal or a panel arrives from; 1 with Reduce Motion |
| `delay-spinner` | 300 ms | `G.Motion.spinnerDelay` | A spinner or skeleton waits this long |
| `hold-spinner` | 500 ms | `G.Motion.spinnerHold` | Once shown, the shortest time it stays |
| `hold-confirm` | 1.5 s | `G.Motion.confirmHold` | The copied check |
| `hold-notice` | 8 s | `G.Motion.noticeHold` | A success notice |
| `guard-click` | 300 ms | `G.Motion.clickGuard` | A card that arrives on its own ignores clicks this long |

`ease-out` and `ease-spring` are the CSS curves the cards use for the Swift ones.

**Spring or ease-out:** a spring (bounce 0) is for what moves or resizes. A change of colour or opacity alone takes `motion-fast`.

**Leaving** is one step shorter than arriving, on design-tokens' `ease-exit`: `MotionToken.exit(reduceMotion:)` gives 120 ms for fast and base, 200 for slow, 250 for modal.

**The demos:** Copy, Notice arrives, Approval card arrives, Progress, Spinner (try Fast and Slow), Run ends, and Agent drawer. The **Reduce Motion** switch (on by itself when the Mac's Reduce Motion is on) shows the fallback: nothing travels or scales, moves become a 120 ms fade, a bar jumps, and the spinner still turns.

**Start and end frames.** The app draws the same rows with its own views (`KOMANDO_APP_PAGE=motion`, `MotionGallery`), with animations off, so the two can be compared side by side as stills. The durations are in the notes under each frame.

**Building blocks in Swift:**
- `.gAnimation(.base, value:)` and `.gTransition(.appear(from: .top))`. Each one follows Reduce Motion by itself.
- `DelayedProgress(isBusy:)`: the spinner that waits 300 ms and stays 500 ms.
- `CopyButton`: the copy icon with its check.
- `ProgressBar`: it eases by itself.
- `Skeleton`: a shimmer band, one turn per `dur-loop-slow` (1.6 s); with Reduce Motion an opacity pulse in place over the same time.
- `.clickGuard()`: for a card that arrives on its own.

`scripts/check-motion.sh` (in CI) fails on a literal curve, `withAnimation` or `.repeatForever` outside `Motion.swift`.

**Still on purpose:** the ⌘K palette, switching places and tabs, keyboard moves in lists, terminal and log text, command output, selection, status dots and pills, rows in long lists, hover coming in, and the system's sheets, alerts and menus.

**iPhone and iPad:** the same tokens and modifiers, checked by the same lint. `G.Motion.animation(_:reduceMotion:)` gives an `Animation` for code that needs one, and `PhoneMotion` has the times as numbers. A spinner in a button's row (Refresh, Verify the Record) and the agent's "Working…" wait delay-spinner; "Copied" stays hold-confirm (1.5 s). The cover the app switcher shows is there at once and fades away over motion-fast when the app comes back. Haptics are for outcomes only:
- success or error when a run, copy or transfer the person started ends while its screen is open;
- warning when a safety question or an approval card appears.

There are no haptics for scrolling, taps through lists or background refreshes. The Mac plays none of these, so its feedback is visual.

**For beginners:** nothing makes you wait, nothing moves unless something changed, and the change is always readable in the first frame.

- Motion: this card is the spec. Reduce Motion: its switch.
