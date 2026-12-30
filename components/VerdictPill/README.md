# VerdictPill

**Scope:** general, for any app.

A connection's verdict: an icon and a word, **Allowed** or **Denied**, in its status colour on an opaque capsule, and an optional quiet caption beside it that says why. In Swift: `VerdictPill(.denied, caption: "rule 1")`, Mac and iOS.

**Provide:** the verdict and, when there is one, the caption in your own words ("rule 1", "no rule", "built-in: DNS", "service was down"). Glamor says the word itself, in English or Indonesian (Diizinkan, Ditolak).

| Item | Mac | iOS |
|---|---|---|
| Pill height | 20 min (`G.Height.pill`), grows with text | padding 4 top and bottom, no fixed height |
| Padding | 6 icon side (`G.Space.pillIconSide`), 8 word side | same |
| Icon | 12, `checkmark.circle` / `nosign`, gap 4 (`G.Space.markIcon`) | follows `caption2`, gap 4 scaled |
| Word | `small` (11/16 medium), `G.ok` / `G.danger` | `caption2` medium |
| Pill to caption | 8 | 8; at accessibility sizes the caption goes under the pill, 4 between |
| Caption | `caption` (12/16), `text3` | `caption`, `text3` |
| Ground | the tone at `opacity-pill` (10%, 16% with Increase contrast) over `card`, opaque | same |

- The word never truncates. On the Mac the caption truncates at its tail on one line and shows whole in the tooltip. On iOS it never truncates: it wraps.
- One VoiceOver element: "Denied, rule 1" ("Ditolak, aturan 1"). The icon is hidden. In a table the phrase is part of the row's label. It is never its own Tab stop.
- The shape differs as well as the colour, so colour is never the only signal.
- No motion, no hover, no disabled state: a verdict is a fact, not a control. A hovered or selected row (any accent theme) leaves the pill as it is.
- Contrast, measured (`VerdictPillTests`), word on its ground: Allowed 4.63 light, 5.57 dark, 4.51 light with Increase contrast, 4.99 dark with Increase contrast; Denied 4.88, 4.59, 4.54, 4.52. The caption holds 4.5:1 on the card, a hovered row and a selected row, copper and olive, in all four modes.
- No caption (nil or empty): the pill alone, with no gap left behind.
- Gallery scene: `swift run GlamorGallery --scene verdict` (add `--accent olive` for the olive theme).
