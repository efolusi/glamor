# FormPage

**Scope:** general, for any app.

A form that fills a page: one centred column that scrolls, at most 640 wide with its 32 sides included, 24 at the top and bottom, and 16 between fields. macOS. In Swift:

```swift
FormPage {
    FormHeader(symbol: "server.rack", tint: G.accentText, title: "New Host")
    FormField(label: "Name") { TextFieldBox(placeholder: "web-1", text: $name, label: "Name") }
    Button("Save") { save() }.primaryButton()
}
```

**Provide:** the content, top to bottom: a **FormHeader**, the fields and the buttons.

- For a short task over the window, use `SheetLayout` (**Sheet**). For a page of sections or lists, use `Page` (**PageSection**), which is wider.
- The fields and the rules for what Return does are on the **TextField** card.
