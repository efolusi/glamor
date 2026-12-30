# Pill

**Scope:** general, for any app. Examples in this card come from komando, the first app built on Glamor; the part does not depend on them.

One or two words of status in a capsule: the text in its tone, the fill the same tone at `opacity-pill` (10%) over an opaque `card` ground, so a hovered row, a `subtle` surface or the window never shows through. In Swift: `Pill(text: "Up", color: G.ok)`. A pill is a capsule like every button.

**Provide:** the word and its tone.

- Use Title Case for states and kinds (Free, Up, Open, Stopped, Job). Use lower case when the word is komando's own (failed).
- Pick the tone by meaning: `ok` for Up, Open, or Free on the Upgrade sheet, `warn` for failed, `danger` for Stopped, and `text2` for a neutral kind. A plan or a feature that is not built yet is not a tinted pill but a **mark** (below).
- Every tone above holds 4.5:1 or more on its 10%-over-card fill in light and dark, wherever the pill sits, so a pill may carry a word by itself. Light: `ok` 4.62, `warn` 4.54, `danger` 4.87, `text2` 6.78. Dark: `ok` 5.56, `warn` 4.74, `danger` 4.61, `text2` 7.62. At 12% `warn` (4.41, light) and `danger` (4.47, dark) fall below 4.5, so the pill uses less tint than an icon tile. Keep `text3` out as a tone: `text2` is the neutral one. `accent` is not a tone: copper as text is 2.72:1 on a card in light; `accentFg` (8.53) or `link` (6.13) carry a word in the brand's colour.

## Marks: Pro and Soon

`Pill(mark: .pro)` says a feature is paid; `Pill(mark: .soon)` says it is not built yet. Same size as a pill (20 high, 8 sides, `small`), drawn as an **outline** with no fill, so it reads on the page, a panel and a card.

| Mark | Word (en, id) | Outline | Word colour | VoiceOver (en, id) |
|---|---|---|---|---|
| Pro | Pro, Pro | 1px `accentEdge`, solid | `accentFg` | "Pro, paid feature", "Pro, fitur berbayar" |
| Soon | Soon, Segera | 1px `border`, dashed (4 on, 4 off, as `DashedDivider`) | `text2` | "Soon, not available yet", "Segera, belum tersedia" |

- The word carries the meaning, never the colour or the outline. The Soon outline is dashed in `border`, which is 1.10 to 1.40:1 on its grounds, so it is close to invisible and is decoration only.
- Place a mark inside a page, next to the thing it names (Settings Sync, Team, AI, Approvals). Never put one on a row of the list of places.
- Both words hold 4.5:1 on the page, a panel, a card, a subtle well and a hovered card in light, dark and both Increase contrast modes; the Pro outline holds 3:1 (`ContrastTests`). The Soon outline has no contrast claim, also with Increase contrast: the word says Soon.
- VoiceOver reads one element with the spoken words, not the word on the mark.
