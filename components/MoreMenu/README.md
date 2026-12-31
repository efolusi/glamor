# MoreMenu

**Scope:** general, for any app.

The ⋯ button that opens a menu of what else can be done with one thing: 28 square, or 24 inside a row. macOS. In Swift:

```swift
MoreMenu(label: "web-1") {
    Button("Rename…") { rename() }
    Button("Delete…", role: .destructive) { askToDelete() }
}
```

**Provide:** `label`, the name of the thing the menu is for (`nil` when there is none), and the menu's items. Optionally `size` (28) and `help`, the tooltip (the default is "More" in the person's language).

- Put the actions people need rarely here; the main one stays a button of its own.
- Under the pointer the symbol turns `text` on the hover fill of its ground. It has no pressed fill: a press opens the menu.
- **VoiceOver** reads "More for web-1", or "More" without a label. Always give the label in a list, or every row has the same name.
