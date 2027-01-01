# Contributing to Glamor

Glamor is licensed under Apache-2.0. HTML cards under `components/` run through the preview script. The SwiftUI library is under `Sources/Glamor/`.

## Layout

Keep the shallow root. `tokens.json`, `components/`, `assets/`, and `Sources/` are the public contract. Do not reintroduce `design/`.

Token values come from Design Tokens: `scripts/vendor-tokens.sh` writes `Sources/Glamor/Generated/GlamorTokens.swift` from a pinned tag, and `Sources/Glamor/macOS/Tokens.swift` and `Sources/Glamor/iOS/Tokens+iOS.swift` turn them into `G`. A shared token is changed in [Design Tokens](https://github.com/efolusi/design-tokens), never here. The root `tokens.json` feeds the HTML preview; `scripts/tokens-json.py` writes its values from the Swift tokens.

Preview cards stay flat: `components/<Name>/preview.html`. Every card has a `README.md` and a `preview.html`, and its README has a `**Scope:**` line under the title: general, for any app, or the one app whose screen it draws. A new folder gets its row in the layout list of [ARCHITECTURE.md](ARCHITECTURE.md#layout).

## Local checks

```bash
python3 scripts/design-preview.py --no-open
scripts/check-colors.sh
scripts/check-sizes.sh
scripts/check-motion.sh
python3 scripts/motion-lines.py    # each card's Motion line names the tokens its view uses
python3 scripts/tokens-json.py --check
scripts/vendor-tokens.sh --check
python3 scripts/check-web.py    # the web component lists, types and variables agree (--write updates the two copies of the list)
python3 scripts/check-docs.py   # no internal numbers, one token namespace, cards and layout list complete
swift test
scripts/test-ios.sh   # the iOS-only tests on a simulator; it refuses (exit 2) when this Mac has none
```

## CI

`.github/workflows/checks.yml` runs one job, `test`, the required check. On a pull request it runs on an Intel Mac (`macos-26-intel`); on a push to main and on a manual run (`workflow_dispatch`) it runs on Apple silicon (`macos-26`). Hosted Apple silicon runners were often not acquired for pull requests, and Intel runners were. A release tag needs `test` green on Apple silicon on the tagged commit: a run that got no runner counts as not run, so rerun it or start it by hand before the tag. The library size limit in `scripts/check-budget.sh` depends on the machine: 11,000,000 bytes on arm64 and 14,000,000 on x86_64.

To see the components in a real Mac window, run `swift run GlamorGallery`: a CardList with a selected row, buttons, the menus, a ProgressBar and a ToggleCard switch. The gallery is not one window any more: `--scene <name>` picks the scene it shows (`components` when you give none; the names are in `Sources/GlamorGallery/Scenes/GalleryScenes.swift`), and a scene needs its own list of controls in `scripts/window/WindowCheck.swift`. With `GLAMOR_GALLERY_SHOTS=/tmp/shots` it saves the window in light and dark, as `glamor-app-<scene>-<mode>.png`, and quits. Turn on Full Keyboard Access (System Settings › Keyboard › Keyboard navigation) to Tab through the focus rings.

To look at the components in light and dark, render the snapshot galleries to a folder: `GLAMOR_SNAPSHOT_DIR=/tmp/shots swift test --filter SnapshotTests` on the Mac, and `TEST_RUNNER_GLAMOR_SNAPSHOT_DIR=/tmp/shots xcodebuild test -scheme Glamor-Package -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:GlamorTests/SnapshotTestsIOS` for iOS. A normal test run skips them.

The same scenes are stored as baselines (`Tests/GlamorTests/Baselines`) and compared by `scripts/check-snapshots.sh`, a step of the release gate. CI compares a change's scenes with the target branch's instead, both rendered on the runner. After a change that moves pixels on purpose, run `scripts/check-snapshots.sh --record`, look at the changed PNGs and commit them with the change (`Tests/GlamorTests/Baselines/README.md` says how, and what the threshold is).

`python3 scripts/design-preview.py` builds the HTML cards and opens `build/design-preview/index.html` (gitignored; `--no-open` only builds it). It loads React 18.3.1 from jsDelivr, so it needs the network.

## Release gate

Before a tag, every step below has passed on the tagged commit. CI runs what a runner can; `scripts/release-gate.sh` runs its steps on a Mac and writes `release-report.md`.

| Step | Command | CI | `release-gate.sh` |
|---|---|---|---|
| Vendored tokens match their tag | `scripts/vendor-tokens.sh --check` | Every run | `vendor-tokens` |
| The newest design-tokens release is pinned | `scripts/vendor-tokens.sh --latest` | Release pull request; a warning on main | `tokens-latest` |
| `tokens.json` holds the Swift values | `scripts/tokens-json.py --check` | Every run | `tokens-json` |
| Colours, sizes, motion | `scripts/check-colors.sh`, `check-sizes.sh`, `check-motion.sh` | Every run | `check-colors`, `check-sizes`, `check-motion` |
| Motion lines of the cards | `scripts/motion-lines.py` | Every run | `motion-lines` |
| Public API and its changelog entry | `scripts/check-api.sh` | Every run | No |
| Component pages, docs | `scripts/component-pages.py`, `scripts/check-docs.py` | Every run | No |
| Web preview and its lists | `scripts/check-web.py`, `scripts/design-preview.py --no-open` | Every run | No |
| Unit and integration tests | `swift test` | Every run | `swift-test` |
| Generic iOS build | `xcodebuild build` | Every run | `ios-build` |
| iOS tests on a simulator | `scripts/test-ios.sh` | Every run | `ios-test` |
| Mac scenes | `scripts/check-snapshots.sh` | Every run, against the target branch (`--against`) | `snapshots`, against the stored baselines |
| A consumer builds | `scripts/check-consumer.sh` | Every run | `consumer-build` |
| Size of the Mac library and `bundle.js` | `scripts/check-budget.sh` | Every run | No |
| Window check | `scripts/check-window.sh` | No | `window-check` |

```bash
scripts/release-gate.sh            # --strict also fails on UNPROVEN window lines
```

Run it on a Mac before a tag, with the 1-minute load (`uptime`) under 10. Every step runs, also after one fails, and prints `PASS` or `FAIL`; the window check adds its own `PASS`, `FAIL` and `UNPROVEN` counts. Logs and the report go to `GLAMOR_GATE_OUT` (default `.build/release-gate`). `release-report.md` lists the candidate commit, every step, the scenes the window check ran and the consumer build's result line; keep it and `window-check.log` with the release. The consumer is `Tests/Consumer`, a small Mac app that depends on Glamor by path, uses only its public API and runs a self-check.

Not measured by any step: the size of the iOS build, the iOS scenes (`scripts/check-snapshots.sh --ios`, by hand), and how the web cards look (no stored pictures).

## Window check

```bash
scripts/check-window.sh            # --strict also fails on UNPROVEN lines
```

Runs `GlamorGallery` on a Mac with macOS 26, logged in, and checks the real window with no person at the keyboard. It captures only that window (`screencapture -l <window id>`) and reads the accessibility tree and key events of its PID. Run it with the Mac idle: one gallery window opens per run.

| Check | How | Needs |
|---|---|---|
| Search placeholder 4.5:1, Deploy label on its glass fill 4.5:1, unfocused search edge 3:1, switch-on track 3:1 | pixels of the capture, in light, dark and with the Increase contrast colours | Screen Recording |
| Label-to-icon gap on the "Daily" menu button | ink gap in pixels against 8 pt times the backing scale | Screen Recording |
| VoiceOver strings, role, selected state, value, target size (a small switch: spacing to the nearest target, 24 pt), `AXPress` | accessibility tree | Accessibility |
| The theme switch is named "Switch to light theme" after the toggle; the search field gets a button named "Clear the search" after typing; the unlabelled spinner is named "Working" | accessibility tree, after the presses | Accessibility |
| The title of a sheet (the gallery opens one with `--open-sheet`) is read as a heading | accessibility tree, in its own run | Accessibility |
| Tab order, Space and Return | key events to the gallery's PID | Accessibility |

It also reads the focus rings after a real Tab, and compares pictures of the four controls only AppKit draws with their baselines. The gallery shows one scene per run (`--scene <name>`), and the script keeps one list of controls per scene (`scenes` in `scripts/window/WindowCheck.swift`).

- **Settings it leaves alone.** Light and dark are the gallery's own `--appearance` argument, and the gallery runs in English (`-AppleLanguages '(en)'`) on a Mac set to any language. The script never changes a system setting. It cannot set SwiftUI's `accessibilityReduceTransparency` or `colorSchemeContrast` (read-only environment values), so the solid (non-glass) path is not drawn in a window; the Increase contrast colours are.
- **Keyboard navigation.** Tab reaches buttons only with System Settings › Keyboard › Keyboard navigation on. With it off, the Tab order and Space and Return on buttons print `UNPROVEN`; with `--strict` the script stops at once instead.
- **Exit codes.** 0: nothing failed. 1: a check failed. 2: it could not run. Screenshots and tables go to `GLAMOR_WINDOW_OUT` (default `.build/window-check`).

A release that changes a label, a role or a control also needs a spot check by ear with VoiceOver on the changed control. A release that changes only colours needs this script and nothing more.

### Short runs

A product's accent theme, in three windows (four with `--increase-contrast`, about a minute): the components scene's strings in light and the named parts' ring check in light and dark, each ring window saved whole as `components-<accent>-<mode>-full.png`:

```bash
scripts/check-window.sh --accent olive --only-ring "Send reports" --only-ring "Auto update" --increase-contrast
```

The same accent on the named parts of another scene with a ring mode: `--accent olive --scene sidebar-a --only-ring "Home"`.

Pictures of any scene in a theme, in three windows (about a minute): light, dark and dark with the Increase contrast colours, each saved whole as `<scene>-<accent>-<mode>-full.png`. It needs no ring and no focusable part, so a scene of marks only works. For a theme other than copper each picture fails when a pixel is near a copper accent value. `--pictures` goes with no `--only-ring`, `--strings` or `--increase-contrast`; a wrong combination exits 2:

```bash
scripts/check-window.sh --scene marks --accent olive --pictures
```

## What the checks do not prove

As of v0.11.0. With Keyboard navigation on, the window check proves Tab order and Space on every button. The rows below are what no step proves, and what was proven instead.

| Not proven | Proven instead |
|---|---|
| Return on buttons (10 controls) | Space presses each button and opens and closes the two menus. On macOS only the default button takes Return; the gallery has none, so Return is reported as a note |
| VoiceOver speech | The accessibility label, role, trait and value of every control, read from the tree, with one name per control |
| The system Reduce Transparency and Increase Contrast settings | A unit test of `GlassPath.choose` for the solid path. A debug palette switch draws the increased-contrast colours in the window, and they are measured |
| Real mouse clicks, including on the button padding | The accessibility frame covers the whole button (at least 24x24, Deploy 68x32) |
| The solid path on macOS 15 and iOS 18 | `#available` checks and unit tests; not run on those systems |
| iOS on a device, and iOS in a window | iOS is built in CI and in the gate (`generic/platform=iOS`), and the iOS-only tests run on an iOS simulator (`scripts/test-ios.sh`, in CI and in the gate), including the 44 high `SidebarItem` mounted in a `UIHostingController` and read from its accessibility tree. It is not run on a device, and not measured in a window |
| The scenes `sidebar-a`, `sidebar-b`, `profile` and `marks`, the ToggleCard switch, `button-shape` | Unit and source tests for the sizes, names and contrast. Their window-check lines need a real Mac window: they run in `check-window.sh`, which CI does not run |
| A product accent theme in the full window check (the gate runs copper only) | `AccentThemeTests` (contrast in all four modes, no copper value in another theme) and the short run `scripts/check-window.sh --accent olive --only-ring "Send reports" --only-ring "Auto update" --increase-contrast` (one ring, no copper pixel, light, dark and dark Increase contrast) |
| The verdict scene in a product accent theme (olive) | `VerdictPillTests` (contrast of the word on its ground in all four modes, copper and olive). In v0.11.0 the copper scan took the Denied pill's danger colour in dark for copper. The scan on `main` leaves status colours out, and has not run in a window yet (#239) |
| `SidebarSearch` typing | Not built: it is a button that opens the app's own command palette; nothing filters the sidebar |
| Indonesian in a window | `LocalisationTests`: every catalog string has `en` and `id` with the same placeholders, the shipped `.lproj` files equal the catalog, and the language falls back to English. The window check reads the English names |

## Rules

- Neutrals carry the interface; color marks the accent (the main action, links, focus, selection, progress), a status, or a kind of item on its icon tile.
- One primary action per screen.
- Tokens only: no literal colors or sizes outside `Sources/Glamor`.
- SF Symbols by name unless `guidelines/iconography.md` says otherwise.
- Motion only when it explains a change (`guidelines/overview.md`).
- Same words and status meanings on every platform.
- **Minimum release age: 14 days.** A new outside dependency, or a version raise of one, is taken only when that release is at least 14 days old. This repository has no JavaScript package manager to enforce it, so it is followed by hand; a newer security fix is taken with its own note in the pull request.
- Prefer shared primitives when generalizing product-specific Page cards.

## Before a PR

- [ ] `python3 scripts/design-preview.py --no-open` succeeds
- [ ] Color / size / motion checks, `scripts/check-web.py`, `scripts/check-docs.py`, `scripts/vendor-tokens.sh --check` and `swift test` pass
- [ ] Light and dark still work when the change is theme-sensitive
- [ ] No secrets or `.env` files
- [ ] `ARCHITECTURE.md` / `README.md` updated if you moved a public path

## License

By contributing, you agree your contributions are licensed under the Apache License 2.0.
