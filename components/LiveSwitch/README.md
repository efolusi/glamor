# LiveSwitch

**Scope:** general, for any app.

A switch that turns a list's live updates on and off, with a dot while new rows stream in. In Swift: `LiveSwitch(isOn: $live, isPaused: scrolledAway)`, and in the section's quiet line while it is paused `LivePausedLine(position: position)`, Mac and iOS.

**Provide:** the state, and `isPaused` while the person is scrolled away from the newest row. The words are "Live updates" ("Pembaruan langsung") unless you pass your own.

| State | Dot | Switch | Quiet line |
|---|---|---|---|
| Live | `ok` | on | the section's own |
| Paused | none | stays on | "512–524 of 1,000. Paused while you scroll." |
| Off | none | off | the section's own |

| Item | Mac | iOS |
|---|---|---|
| Dot | 6 (`G.Dot.d6`), gap 8 | 8 (`G.Dot.d8`), grows with text |
| Words | `caption` medium | `small` medium |
| Switch | 32 by 18, gap 8 | the system switch |
| Target | the whole phrase, 28 min | the switch, in a row 44 min |
| Paused line | `caption` in `text2`, even digits, wraps | same |

- The updates go on by themselves once the person is back at the newest row: the app clears `isPaused`. The switch never turns itself off.
- Say the pause in words: the missing dot alone is not enough. `LivePausedLine` takes the place of a **DataTable** readout; with no position it reads "Paused while you scroll."
- Put it at the trailing edge of the section head: there the words and the switch stand still when the dot comes and goes.
- VoiceOver: one switch, on or off, "Live updates"; paused it is "Live updates, Paused while you scroll". The dot and the words are not read apart.
- No motion. The dot stands still: live is a status, and only a loading wait may loop.
- Contrast, measured (`LiveSwitchTests`): the dot holds 3:1 and the line 4.5:1 on the panel and the window, in light, dark and both with Increase contrast.
- Gallery scene: `swift run GlamorGallery --scene live`.
