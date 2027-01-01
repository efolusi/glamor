# CardSectionLabel

**Scope:** general, for any app.

The name of a group above a card of rows, in small capitals. macOS. In Swift: `CardSectionLabel("Production")`, with the group's **CardList** under it.

**Provide:** the title, written as you would say it: "Production", not "PRODUCTION". The part draws the capitals for the app's language.

- Use it when a page shows one card per group. It starts 16 in, in line with the names in the card.
- In a side list, use `ListSectionLabel` (**ListRow**). For a section of a page, use **SectionTitle**.
- **VoiceOver** reads the title as you wrote it, as a heading.
