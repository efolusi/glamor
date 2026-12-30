# BackLink

**Scope:** general, for any app.

The back link of a panel header, with its crumb: **‹ Connections / Connection 12**. In Swift: `BackLink("Connections", current: "Connection 12") { … }`, Mac and iOS.

**Provide:** the name of the place it goes back to and this page's name, as the app shows them, and the action. Glamor says "Back to …" itself, in English or Indonesian.

| Item | Mac | iOS |
|---|---|---|
| Height | 32 min (`G.Height.control32`) | 44 min (`G.touch`), grows with text |
| Link | `bodyMedium` in `G.link`, `chevron.left` 16, gap 8 (`G.Space.labelIcon`) | 17 point (`headline` at the regular weight), the chevron scales |
| Crumb | "/" in `text3`, 12 each side, then the page's name in `titleM` | not drawn: the page's name is the page's own heading (`DetailPanel` title) |

- VoiceOver: one button, "Back to Connections" ("Kembali ke Sambungan"); the page's name is a heading. The chevron and the "/" are not read.
- The link colour, never `accent` as text. Contrast, measured (`ConnectionPartsTests`): `G.link` on the panel holds 4.5:1 in light, dark and both with Increase contrast.
- Focus: the Mac's focus ring on the link (`plainFocusButton`). No motion, no hover change.
- Gallery scene: `swift run GlamorGallery --scene connection`.
