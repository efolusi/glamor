# Decor

**Scope:** general, for any app.

A still pattern behind a hero or a section: `mesh`, `noise`, `grid` or `dots`, drawn from the accent and text colours, so dark mode and a product's own accent reach it. macOS, iPhone and iPad. In Swift:

```swift
Text("Welcome").font(.title).foregroundStyle(G.text)
    .frame(maxWidth: .infinity, minHeight: 200)
    .background { Decor(.mesh, fade: true) }
```

**Provide:** the pattern (`mesh` by default). `fade: true` fades it out toward the bottom edge.

- One pattern per section, and only where the page gains something from it. Lists, forms and other working screens have none (`guidelines/overview.md`, "Layout rules").
- Put only `G.text` or `G.text2` on it. `G.text3` and small light text are not readable over every pattern.
- It takes no clicks, never moves, and VoiceOver skips it. With Increase Contrast it is not drawn at all.
