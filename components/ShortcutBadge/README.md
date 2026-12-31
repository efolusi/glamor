# ShortcutBadge

**Scope:** general, for any app.

A keyboard shortcut in a 16 high badge, in `small`: a hairline around it, or a tint of the ink when it sits on a primary button. macOS. In Swift: `ShortcutBadge(text: "⌘N")`.

**Provide:** the keys as macOS writes them (⌃⌥⇧⌘, then the key).

- A primary button draws its own: `Button("Send", action: send).primaryButton(shortcut: "⌘↩")`.
- The badge only shows the keys. The shortcut itself is SwiftUI's `.keyboardShortcut`.
- Leave it off rows: a row's shortcut lives in its menu and its tooltip.
