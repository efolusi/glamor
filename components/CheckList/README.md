# CheckList

**Scope:** general, for any app.

The result of a tool's self-check, one row per check. In Swift: `CheckList([CheckItem(name: "Sensor may start", status: .needsAttention, key: "sensor: permission", detail: "The service is not allowed to start its sensor.", support: "…")])`, Mac and iOS.

**Provide:** the checks in the order to show them, each with a plain name and a status: `passed`, or `needsAttention` (it failed or could not run). Add the check's own short name (`key`), one line on what is wrong (`detail`) and the tool's message with its fix (`support`).

| Item | Mac | iOS |
|---|---|---|
| Row gap | 10 (space-2.5) | same |
| Icon | 16 (`G.Icon.md`), gap 10 (space-2.5) | scales with `subheadline` |
| Passed | `checkmark.circle` in `ok` | same |
| Needs attention | `exclamationmark.circle` in `danger` | same |
| Name | `body` | `body` |
| Key | `monoS` in `text3` on `subtle`, radius 4; under the name when they do not fit on one line | `monoTiny` |
| Line | `caption` in `text2`, 4 under the name | `caption` |
| Details for support | `caption` medium in `text2` with a chevron, gap 8 (`G.Space.labelIcon`), 24 min | 44 min (`G.touch`) |
| Opened message | `mono` in `text2` on `subtle`, radius 8, padding 8; can be selected | `monoSmall` |

- The title, when the checks ran and how many failed are the app's words: a **DetailPanel**'s title and subtitle, and a line after the list.
- A group of checks is one row with its count as the line ("2 of 16 sensor checks need attention.").
- Colour is never the only sign: the icon's shape differs, and VoiceOver says "Passed" ("Lulus") or "Needs attention" ("Perlu diperhatikan").
- VoiceOver: one element per check, "Sensor may start, sensor: permission. The service is not allowed to start its sensor."; the button is "Details for support: Sensor may start", collapsed or expanded.
- The opened message is there to send on: select it, use VoiceOver's "Copy" ("Salin") action, or on the Mac Tab to it and press ⌘C.
- Every text is cleaned (`DisplayText`), so a command's output can be passed as it is: no escape code or direction override is shown, spoken or copied.
- Keep `id` the same when the checks run again (the key does that), so an open message stays open.
- No motion.
- Contrast, measured (`CheckListTests`): the icons hold 3:1 and the words 4.5:1 on the panel, a card and the sunken ground, in light, dark and both with Increase contrast.
- Gallery scene: `swift run GlamorGallery --scene checks`.
