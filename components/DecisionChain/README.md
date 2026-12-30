# DecisionChain

**Scope:** general, for any app.

An ordered list of how a verdict was reached: the rules, a rule that matched with its id, a built-in switch, the mode. In Swift: `DecisionChain(verdict: .denied, steps: [DecisionStep(symbol: "nosign", title: "Rule 1 matched", detail: "Deny wget", key: "r-1", role: .decided), …])`, Mac and iOS.

**Provide:** the verdict, and the steps in the order they ran, each with its icon, words and role: `checked` (looked at, did not decide), `decided`, or `skipped` (not needed).

| Item | Mac | iOS |
|---|---|---|
| Row gap | 12 (`G.Space.s12`) | same |
| Icon | 16 (`G.Icon.md`), gap 8 (`G.Space.labelIcon`) | scales with `subheadline` |
| Title | `bodyStrong`; a skipped step `body` in `text2` | `bodyStrong`; skipped `body` in `text2` |
| Line | `caption` in `text2`; the key `monoS` on `subtle`, radius 4 | `caption`; key `monoTiny` |
| Icon colour | the deciding step `G.ok` (allowed) or `G.danger` (denied); others `text3` | same |

- Colour is never the only sign: the deciding step's title is semibold, and VoiceOver says "decided here" ("diputuskan di sini") after it.
- One VoiceOver element per step, "Rule 1 matched, Deny wget r-1"; the icon is hidden. No control, no motion.
- Contrast, measured (`ConnectionPartsTests`): the deciding icons hold 3:1 on a card, `text3` and `text2` hold 4.5:1, in light, dark and both with Increase contrast.
- Gallery scene: `swift run GlamorGallery --scene connection`.
