# FilterField

**Scope:** general, for any app.

A 28 high field that narrows a long list as the person types: a magnifier, the text, and a clear button once there is text. macOS. In Swift: `FilterField(placeholder: "Filter services", text: $filter)`.

**Provide:** a placeholder that names what is filtered, and a binding.

- It filters what is already on the screen. A page's main search is a **SearchBar**; the app's one search is ⌘K.
- The clear button is a 24 target around a 12 glyph.
- **VoiceOver** names the field by its placeholder and the button "Clear the filter".
