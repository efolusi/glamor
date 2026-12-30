# Ecosystem

Three public repos, one brand language:

| Repo | Job |
|---|---|
| [efolusi/design-tokens](https://github.com/efolusi/design-tokens) | Shared token names and values; exports for web and native |
| [efolusi/meridian](https://github.com/efolusi/meridian) | Web: CSS, React, CDN / npm |
| [efolusi/glamor](https://github.com/efolusi/glamor) (this repo) | Native: SwiftUI for Mac, iPhone and iPad, HTML previews |

## How they relate

1. **Design Tokens** owns shared names and values. Meridian and Glamor consume exports; they should not invent conflicting roles.
2. **Meridian** maps tokens into CSS and React for browsers.
3. **Glamor** maps the same roles into Swift (`G`) and keeps HTML cards for visual review.

Glamor's Swift values come from Design Tokens: `scripts/vendor-tokens.sh` copies `tokens/native/GlamorTokens.swift` of a pinned tag into `Sources/Glamor/Generated/`, and `--check` fails when the copy is stale. The root `tokens.json` feeds the HTML preview cards only; `scripts/tokens-json.py` writes its values from the Swift tokens.

## Shared values and platform scales

A shared value is the same number on the web and in Glamor. A platform scale says which of the shared values a platform uses, or what it takes from the system instead. `PlatformScaleTests` checks the Mac rows.

| Kind | Mac | iPhone and iPad | In Design Tokens, not on Glamor's scale |
|---|---|---|---|
| Radius | Shared: 4, 6, 8, 12, 16 (`radius-xs`, `radius-xs-plus`, `radius-sm-minus`, `radius-md-minus`, `radius-md`), chosen by height | Shared: 4, 8, 12 | 10, 14, 22, 28 |
| Control height | Shared: 24, 28, 32, 40 (`control-h-xs`, `-sm`, `-sm-plus`, `-md-plus`); standard is 32 | Shared: 44 or more (`tap-min`) for anything you tap | 36 (the web's `control-h-md`), 52 |
| Type size | Shared: 11, 12, 13, 16, 18, 21 (`text-2xs` to `text-2xl`) | Platform: the iOS text styles, 20, 17, 15, 13, 12, 11 at the default setting, growing with Dynamic Type | 9, 10, 14, and 26 and up |
| Color | Shared, by role (next table) | Shared, by role | Roles Glamor has no part for |

Glamor keeps short names for the color roles, because a view writes them often. Each is one Design Tokens role:

| Glamor (`G`) | Design Tokens |
|---|---|
| `window` | `surface-page` |
| `panel` | `surface-panel` |
| `card`, `cardHover` | `surface-card`, `surface-card-hover` |
| `subtle` | `surface-sunken` |
| `field` | `surface-subtle` |
| `text`, `text2`, `text3` | `text-primary`, `text-secondary`, `text-muted` |
| `border`, `controlEdge` | `border-default`, `border-control` |
| `link` | `text-link` |
| `accent`, `accentHover`, `accentPressed`, `onAccent` | `accent`, `accent-hover`, `accent-active`, `accent-contrast` |
| `accentFg`, `selectedMarker` | `accent-subtle-fg` |
| `focus` | `focus-ring-color` |
| `ok`, `warn`, `danger` | `success-600`, `warning-600`, `danger-600` |

## Local to Glamor

- `Sources/`
- `components/`
- `scripts/`
