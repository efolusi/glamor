# IsometricScene

**Scope:** general, for any app.

A small isometric picture of something that passes a gate: a source, a gate in the accent and a destination on one slab, with a dashed link on the ground. It repeats at a glance what the words beside it say. In Swift: `IsometricScene(.allowed).frame(width: 128)`, Mac and iOS.

**Provide:** the variant, and a width when the picture is smaller than its widest, 220.

| Variant | Link | In the gate |
|---|---|---|
| `allowed` | `ok`, source to destination | open |
| `denied` | `danger`, source to the block | a `danger` block |
| `mixed` | both of the above | a `danger` block, beside the open way |
| `empty` | none | open, with a lamp over the beam |
| `stopped` | `text3`, sparse, source to the sill | a plain sill; the gate loses its accent |
| `warning` | `warn`, source to the sill | a `warn` sill |

| Item | Value, in the scene's units (134 by 70 on the ground) |
|---|---|
| Edge | 1.2, `illustrationInk`, never thinner than 1 point |
| Link | 1.6, dashes 3 on and 3 off (stopped: 2 on and 4 off), never thinner than 1 point |
| Plain faces | `illustrationFaceTop`, `illustrationFaceLeft`, `illustrationFaceRight`; the slab's top is `subtle` |
| Accent faces | `illustrationAccentTop`, `illustrationAccentLeft`, `illustrationAccentRight`, or the same mixes of the product's own accent |

- **Links.** A link lies on the ground along the two ground axes, from the centre of one part to the centre of the other, with one bend at most. Every part is painted over it, so neither end shows. It runs under no third part, and at least four of its dashes show (`IsometricSceneTests`).
- It fills the width it is given up to 220 and keeps its shape. Every variant has the same frame, so a change of variant moves nothing.
- One in a card's corner or above an empty state. Never in a row, a list or a toolbar, and never the only place that says a state: the words beside it do.
- **VoiceOver** skips it. Only where no words say the same, give it a `label`; it is then one picture with that name.
- **Right to left** it is mirrored, because it shows a direction: the source is on the right. The light stays on the same side, so the left faces keep their colour.
- Motion: none, unless the app asks with `runsLinks: true` → motion-progress (the dashes move on along the links once, the first time the window can be seen). Reduce Motion: nothing moves. iPhone: none.
- Contrast, measured: every link and every edge on a plain face holds 3:1 in light, dark and both with Increase contrast.
- Gallery scene: `swift run GlamorGallery --scene isometric`.
