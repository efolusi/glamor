# ExplainBox

**Scope:** general, for any app.

A quiet box under a headline that answers one "what does this mean" question, with an optional link. In Swift: `ExplainBox(symbol: "questionmark.circle", title: "How sure is this name?", text: "…")`, or with `link: "See the real connection") { … }`, Mac and iOS.

**Provide:** an icon, the question as a title, a short answer, and a link only when there is a next place to go.

| Item | Mac | iOS |
|---|---|---|
| Ground | `subtle` (surface-sunken), radius 8 | same |
| Padding | 10 top and bottom, 12 at the sides | same |
| Icon | 16 (`G.Icon.md`) in the accent's brown (`subtleFg`), gap 8 | scales with `subheadline` |
| Words | title `bodyStrong`, answer `caption` in `text2` | `bodyStrong`, `caption` |
| Link | `caption` medium in `G.link` with a chevron, 24 min (`G.Height.control24`) | 44 min (`G.touch`) |

- Use it only for a state that needs an answer; a normal row has none.
- VoiceOver: the title and the answer are one element ("Address check, nothing sent. Before connecting…"); the link is its own button and Tab stop.
- Contrast, measured (`ConnectionPartsTests`): the title, the answer and the link hold 4.5:1 on the sunken ground, the icon 3:1, in light, dark and both with Increase contrast.
- No motion.
- Gallery scene: `swift run GlamorGallery --scene connection`.
