# Architecture

How Glamor's pieces fit. Read this before moving or renaming public paths.

## Layout

This is the one list of the repository's folders; `scripts/check-docs.py` fails when a folder is missing from it.

| Path | What it is |
|---|---|
| `tokens.json` | The tokens the HTML preview cards read (color, type, space, motion), with values written from the Swift tokens by `scripts/tokens-json.py`; Swift reads the values vendored from Design Tokens in `Sources/Glamor/Generated/` |
| `design-system.json` | The name, the library versions and the asset groups of the web preview; `scripts/check-web.py` compares them with what the preview loads |
| `public-api.txt` | Every public symbol of the library and its platform (`scripts/public-api.py` writes it; CI compares) |
| `assets/` | Brand files: `glamor.svg`, the logo (one colour, shape only; paint it through a CSS mask). The marks of all Efolusi products come from `efolusi/efolusi` (`public/<product>.svg`) |
| `components/` | Flat HTML preview cards, one folder per part (`components/<Name>/README.md` and `preview.html`), and the shared `bundle.js`, `bundle.css` and `index.d.ts`. The one list of web components is `api` at the end of `bundle.js`; `scripts/check-web.py --write` writes its two copies |
| `guidelines/` | The guides: [consuming.md](guidelines/consuming.md) for an app that uses Glamor, overview, iconography, ecosystem, quality review |
| `Package.swift` | The `Glamor` library for macOS 15 and iOS 18, and the `GlamorGallery` app |
| `Sources/Glamor/macOS/` | The Mac parts and tokens (`Tokens.swift` holds `G`) |
| `Sources/Glamor/iOS/` | The iPhone and iPad parts and tokens; every file ends in `+iOS` |
| `Sources/Glamor/Motion/` | `G.Motion`, its tokens and modifiers, on both platforms |
| `Sources/Glamor/Places/` | The place registry: one list for the sidebar, ⌘K and the phone tabs, and the sidebar count; Foundation only, the app holds the data |
| `Sources/Glamor/Marks/` | Small marks on both platforms: `PlanMark`, `VerdictPill`, `FoldChip` |
| `Sources/Glamor/Controls/` | Controls on both platforms in one file each: `LiveSwitch` with its `LivePausedLine` |
| `Sources/Glamor/Text/` | Text parts on both platforms: `DisplayText`, the table position readout, `CheckList` |
| `Sources/Glamor/Theme/` | `AccentTheme`, a product's own accent |
| `Sources/Glamor/Glass/` | Warm glass and its solid path for Reduce Transparency and Increase Contrast |
| `Sources/Glamor/Shapes/` | The control shape shared by the parts |
| `Sources/Glamor/Decor/` | Backdrops |
| `Sources/Glamor/Illustration/` | Pictures drawn from the `illustration*` tokens, on both platforms: `IsometricScene` |
| `Sources/Glamor/Haptics/` | `GHaptic`, for iPhone |
| `Sources/Glamor/Localisation/` | How Glamor picks the language of its own words |
| `Sources/Glamor/Resources/` | `Localizable.xcstrings` (English and Indonesian) and the `en.lproj` and `id.lproj` files written from it |
| `Sources/Glamor/Generated/` | `GlamorTokens.swift`, vendored from Design Tokens |
| `Sources/GlamorGallery/` | The gallery app (`swift run GlamorGallery`): `Scenes/` holds one scene per `--scene`, `Resources/` its words |
| `Tests/GlamorTests/` | The unit, source and snapshot tests (`swift test`); `Baselines/` holds the snapshot baselines |
| `Tests/Consumer/` | A small Mac app that depends on Glamor by path; the release gate builds it on the candidate |
| `scripts/` | The preview build, the colour, size, motion, API and docs checks, the window checks (`check-window.sh`, with `window/`), the consumer build and the release gate |
| `.github/` | The CI workflow (`workflows/checks.yml`) and the issue and pull request forms |
| `build/` | Preview output; gitignored, never edited by hand |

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
2. Swift reads the token values vendored from Design Tokens (`Sources/Glamor/Generated/GlamorTokens.swift`, written by `scripts/vendor-tokens.sh`). The root `tokens.json` feeds the preview; `scripts/tokens-json.py` writes its values from `G`, and CI fails when they differ.
3. Shared token names belong in [design-tokens](https://github.com/efolusi/design-tokens). Web lives in [Meridian](https://github.com/efolusi/meridian). See [guidelines/ecosystem.md](guidelines/ecosystem.md).

## Check locally

```bash
python3 scripts/design-preview.py --no-open
```

Open `build/design-preview/index.html`. Blank cards usually mean the jsDelivr React scripts failed to load.
