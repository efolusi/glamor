# CopyButton

**Scope:** general, for any app.

A 24 ghost icon button that copies a text and says so. macOS. In Swift: `CopyButton(text: address, help: "Copy the address")`.

**Provide:** the text. Give `help` when there is more than one on the screen: it is the tooltip and the name VoiceOver reads (the default is "Copy" in the person's language).

- The text is copied as it is, less the control characters a terminal acts on; line breaks and tabs stay.
- Inside a detail panel use `DetailCopyField`, which has this button and names it by its field.

- Motion: copied → motion-fast (`square.on.square` is replaced by a `checkmark` in `ok`), back after hold-confirm (1.5 s). Reduce Motion: the same short fade. iPhone: none, the part is macOS only.
- **VoiceOver** hears "Copied" when the text is on the pasteboard.
