# Architecture

How Glamor's pieces fit. Read this before moving or renaming public paths.

## Layout

```
glamor/
├── tokens.json · design-system.json
├── assets/ · components/   # brand files; flat HTML preview cards
├── guidelines/
├── Package.swift         # one library: Glamor (macOS 15, iOS 18)
├── Sources/Glamor/        # macOS/, iOS/ (files end in +iOS), Places/ (registry and the sidebar count, no SwiftUI), Marks/, Text/, Localisation/, Generated/
│   └── Resources/          # Localizable.xcstrings (en, id); en.lproj/, id.lproj/ written from it
├── scripts/                # design-preview.py, check-*.sh
├── Tests/ · build/         # build/ is gitignored preview out
└── README, ARCHITECTURE, CONTRIBUTING, SECURITY, …
```

## Rules

1. **Root paths are a contract.** `tokens.json`, `assets/`, `components/`, and `Sources/` stay at the repo root. Do not put them under `design/` again.
2. **Keep it shallow.** One folder per preview card: `components/<Name>/`. Scripts reach the root with one `../`.
3. **Swift is runtime; HTML is preview.** `Sources/` implements the system. `components/` is the catalog for `scripts/design-preview.py`.

## Authored vs generated

| Path | Who writes it | Notes |
|---|---|---|
| `tokens.json`, `Sources/` (except `Generated/` and the `.lproj` files), `components/`, `guidelines/` | Authors | Commit these |
| `Sources/Glamor/Generated/GlamorTokens.swift` | `scripts/vendor-tokens.sh` from design-tokens (pinned tag) | Commit it; never edit by hand |
| `Sources/*/Resources/Localizable.xcstrings` (Glamor and GlamorGallery) | Authors, in English and Indonesian | Commit it; `LocalisationTests` fails on a string without `en` or `id` |
| `Sources/*/Resources/{en,id}.lproj/Localizable.strings` | `scripts/generate-strings.py` from the catalog | Commit them; never edit by hand. The targets ship these because not every toolchain compiles a `.xcstrings`; a test fails when they differ from the catalog |
| `build/design-preview/` | `scripts/design-preview.py` | Local only, gitignored |

Do not edit files under `build/`. Regenerate them.

## Invariants

1. Preview reads `tokens.json`, `design-system.json`, `assets/`, and `components/` from the repo root.
2. Swift reads the token values vendored from Design Tokens (`Sources/Glamor/Generated/GlamorTokens.swift`, written by `scripts/vendor-tokens.sh`). The root `tokens.json` feeds the preview and is kept aligned with them by hand.
3. Shared token names belong in [design-tokens](https://github.com/efolusi/design-tokens). Web lives in [Meridian](https://github.com/efolusi/meridian). See [guidelines/ecosystem.md](guidelines/ecosystem.md).

## Check locally

```bash
python3 scripts/design-preview.py --no-open
```

Open `build/design-preview/index.html`. Blank cards usually mean the jsDelivr React scripts failed to load.
