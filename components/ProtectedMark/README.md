# ProtectedMark

**Scope:** general, for any app.

The one mark of a protected item: a small lock in `warn`, alone, after the item's name. macOS and iOS. In Swift: `ProtectedMark()`, or `ProtectedMark(label: "Protected: every change needs your confirmation")`.

**Provide:** nothing, or the sentence VoiceOver should read in place of "Protected" (said in the person's language).

- Use it for one meaning only: a change to this item asks first. It is not a mark for a secret or a paid feature (**Pill** has Pro).
- In a table give it a column of its own, `ProtectedMark.slot` wide plus the cell's padding (macOS).
- On iOS the lock grows with Dynamic Type.
