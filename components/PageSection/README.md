# PageSection

**Scope:** general, for any app.

A section of a page: a **SectionTitle**, something at the right end of its row, and the content 16 below. macOS. In Swift: `PageSection("Hosts", subtitle: "2 running") { rows }`, or with a link:

```swift
PageSection(title: "Hosts", subtitle: "2 running") {
    LinkButton(title: "View all 12", action: showAll)
} content: {
    rows
}
```

**Provide:** the title in sentence case, an optional line under it, and the content.

- Put sections in a `Page`, which scrolls them, keeps them 24 apart and holds the column to 1280.
- One thing at the right: a **LinkButton** or one compact secondary button.
- **VoiceOver** reads the title as a heading.
