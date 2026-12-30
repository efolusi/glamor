# ChipRow

**Scope:** general, for any app.

One row of chips that filters a list: **All** first, then one chip per choice, 8 apart, 28 high. It scrolls sideways when the chips do not fit. macOS. In Swift: `ChipRow(chips: groups, selection: $group)`, where a `nil` selection is All.

**Provide:** the choices and a binding to the chosen one. Optionally `allTitle` (the default is "All" in the person's language) and `prefix`, put before every choice.

- Pressing the chosen chip again goes back to All, so a filter is never a dead end.
- The look of one chip is on the **Chip** card. For a choice that is not a filter, use `.chipButton(selected:)` on your own button.
- **VoiceOver** reads each chip as a button and the chosen one as selected.
