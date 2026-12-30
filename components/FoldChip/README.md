# FoldChip

**Scope:** general, for any app.

A row that stands for itself and identical neighbours shows **×N** with a chevron, and opens in place to show each. In Swift: `FoldChip(count: 8, isOpen: false)`, Mac and iOS.

**Provide:** the number of rows the fold stands for (itself included) and whether it is open. Your row is the control: it is the Tab stop and the button that opens the fold, and it puts `FoldChip.spoken(count, isOpen:)` in its own label. Glamor says the phrase itself, in English or Indonesian.

| Item | Mac | iOS |
|---|---|---|
| Height | 20 min (`G.Height.pill`), grows with text | padding 2 top and bottom, no fixed height |
| Padding | 6 chevron side (`G.Space.pillIconSide`), 8 count side | same |
| Chevron | 12, `chevron.down` folded / `chevron.up` open, semibold, gap 4 (`G.Space.markIcon`) | follows `caption2`, gap 4 scaled |
| Count | `small` size (11/16) semibold, tabular digits, `text2`, grouped for the text's language, not the region ("×1,000", "×1.000") | `caption2` semibold |
| Ground | `subtle` (surface-sunken), opaque capsule | same |

- One VoiceOver element: "8 like this, open to see each" ("8 serupa, buka untuk melihat masing-masing"); open: "8 like this, shown below" ("8 serupa, ditampilkan di bawah"). The chevron and the count are not read on their own.
- A count under 2 draws nothing: one row is not a fold.
- The chevron's shape says folded or open; colour never does.
- No motion, no hover, no disabled state: the chip is a mark. A hovered or selected row (any accent theme) leaves it as it is.
- Contrast, measured (`FoldChipTests`): the count on its ground holds 4.5:1 in light, dark and both with Increase contrast.
- Gallery scene: `swift run GlamorGallery --scene fold` (add `--accent olive` for the olive theme).
