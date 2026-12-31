# MenuPicker

**Scope:** general, for any app.

One choice from a list, drawn as a secondary button with a chevron so it matches the buttons beside it: 32 high, 28 with `compact: true` or `.controlSize(.small)`. The system menu opens it. macOS. In Swift:

```swift
MenuPicker(title: period.name, selection: $period) {
    Text("Daily").tag(Period.daily)
    Text("Weekly").tag(Period.weekly)
}
```

**Provide:** the title the button shows (the chosen value's name), a binding, and the options with their tags.

- For two to four choices that fit side by side, use a **Segmented** control.
- **VoiceOver** reads the title as the button's name.
