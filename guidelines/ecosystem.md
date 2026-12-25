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

Glamor's Swift values come from Design Tokens: `scripts/vendor-tokens.sh` copies `tokens/native/GlamorTokens.swift` of a pinned tag into `Sources/Glamor/Generated/`, and `--check` fails when the copy is stale. The root `tokens.json` feeds the HTML preview cards only.

## Local to Glamor

- `Sources/`
- `components/`
- Product journeys and UX notes under `guidelines/`
- `scripts/`
