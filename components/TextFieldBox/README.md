# TextFieldBox

**Scope:** general, for any app.

A one-line text input in Glamor's box: 32 high, 28 when `compact`, with one focus border. macOS. In Swift: `TextFieldBox(placeholder: "web-1", text: $name, label: "Host name")`.

**Provide:** a placeholder, a binding, and `label`, what VoiceOver calls the field. `mono` is for values read literally (an address, a port); `secure` hides what is typed.

- Put it in a `FormField`, which draws the visible label and the help line. The rules for forms are on the **TextField** card.
- A placeholder is an example, never the only label.
- For your own content in the same box, use `FieldBox(focused:compact:)` and pass the focus you track.
