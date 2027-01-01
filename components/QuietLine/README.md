# QuietLine

**Scope:** general, for any app.

One quiet line in a section that has nothing to show: "Nothing is running." macOS. In Swift: `QuietLine("Nothing is running.")`.

**Provide:** the sentence.

- Use it where the page has other sections, so an empty one stays small: the line is 40 high, as a row is. When the whole page or list is empty, use **EmptyState**.
- It is for a state, not a failure. When a read failed, use **ErrorBanner**.
