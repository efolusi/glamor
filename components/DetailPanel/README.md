# DetailPanel

**Scope:** general, for any app.

The panel that shows one selected item (an inspector). On the Mac it sits on the right of the window, 340 wide; on iOS it is a page the caller pushes in a `NavigationStack`. In Swift:

```swift
DetailPanel(title: "Connection 10", subtitle: "Today, 11:07") {
    DetailFields {
        DetailField("Account", text: "1001")
        DetailField("Verdict", spoken: "Allowed, no rule") { VerdictPill(.allowed, caption: "no rule") }
    }
    DetailDivider()
    DetailFields { DetailCopyField("SHA-256", value: hash) }
    // actions last, in the caller's buttons
}
```

**Provide:** the title, an optional quiet line under it, the fields and the actions, all in your own words. Glamor says only "Copy" (Salin) on the Copy button.

| Item | Mac | iOS |
|---|---|---|
| Width | 340 (`G.Width.inspector`), as tall as its parent | the screen |
| Ground | `panel`, a hairline `border` on the leading edge | `window` |
| Padding, gap between parts | 20, 20 | 16, 16 |
| Title | `titleS` (16/20 semibold), a heading | `G.title` (20 semibold), a heading |
| Line under the title | `caption`, `text3`, 2 below the title | same |
| Field | label column 84 (`text3`), 12, the value | label (`caption`, `text3`) above the value, 2 between |
| Between fields | 10 (`space-2.5`) | 10 |
| Copy field | value in mono on one line, cut in the middle, whole in its tooltip; `CopyButton` 24 | value in mono, wrapping at any character without hyphens; a Copy button of 44 |

- Values wrap; they never truncate (the copy field on the Mac is the one exception, and its value is whole in the tooltip and on the pasteboard). Values can be selected.
- VoiceOver: the panel is one container named by its title. Each field is one element, "Account, 1001": a text field says its text; a field with any other value view takes `spoken:`, the value in words. The copy field reads "SHA-256, <value>", then its button "Copy SHA-256" ("Salin SHA-256"), which says "Copied" when pressed.
- The content scrolls when it is taller than the window. No motion of its own: swap the content when the selection changes.
- Light, dark and Increase contrast come from the tokens: the muted label holds 4.5:1 on the panel in all four modes (`DetailPanelTests`).
- Picture: `GLAMOR_REVIEW_SHOTS=<folder> swift test --filter ReviewShotsTests/detailPanel` (Mac); `scripts/test-ios.sh` with `TEST_RUNNER_GLAMOR_REVIEW_SHOTS` for the iPhone page.
