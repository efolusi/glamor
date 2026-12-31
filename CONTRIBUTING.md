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
python3 scripts/check-docs.py   # no internal numbers, one token namespace, cards and layout list complete
swift test
scripts/test-ios.sh   # the iOS-only tests on a simulator; it refuses (exit 2) when this Mac has none
```

## CI

`.github/workflows/checks.yml` runs one job, `test`, the required check. On a pull request it runs on an Intel Mac (`macos-26-intel`); on a push to main and on a manual run (`workflow_dispatch`) it runs on Apple silicon (`macos-26`). Hosted Apple silicon runners were often not acquired for pull requests, and Intel runners were. A release tag needs `test` green on Apple silicon on the tagged commit: a run that got no runner counts as not run, so rerun it or start it by hand before the tag. The library size limit in `scripts/check-budget.sh` depends on the machine: 11,000,000 bytes on both arm64 and x86_64.

To see the components in a real Mac window, run `swift run GlamorGallery`: a CardList with a selected row, buttons, the menus, a ProgressBar and a ToggleCard switch. The gallery is not one window any more: `--scene <name>` picks the scene it shows (`components` when you give none; the names are in `Sources/GlamorGallery/Scenes/GalleryScenes.swift`), and a scene needs its own list of controls in `scripts/window/WindowCheck.swift`. With `GLAMOR_GALLERY_SHOTS=/tmp/shots` it saves the window in light and dark, as `glamor-app-<scene>-<mode>.png`, and quits. Turn on Full Keyboard Access (System Settings › Keyboard › Keyboard navigation) to Tab through the focus rings.

To look at the components in light and dark, render the snapshot galleries to a folder: `GLAMOR_SNAPSHOT_DIR=/tmp/shots swift test --filter SnapshotTests` on the Mac, and `TEST_RUNNER_GLAMOR_SNAPSHOT_DIR=/tmp/shots xcodebuild test -scheme Glamor-Package -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:GlamorTests/SnapshotTestsIOS` for iOS. A normal test run skips them.

The same scenes are stored as baselines (`Tests/GlamorTests/Baselines`) and compared by `scripts/check-snapshots.sh`, a step of the release gate. After a change that moves pixels on purpose, run `scripts/check-snapshots.sh --record`, look at the changed PNGs and commit them with the change (`Tests/GlamorTests/Baselines/README.md` says how, and what the threshold is).

`design-preview.py` loads React from jsDelivr (needs network). Output is under `build/` (gitignored).

## Rules

- Neutrals carry the interface; color marks the accent (the main action, links, focus, selection, progress), a status, or a kind of item on its icon tile.
- One primary action per screen.
- Tokens only: no literal colors or sizes outside `Sources/Glamor`.
- SF Symbols by name unless `guidelines/iconography.md` says otherwise.
- Motion only when it explains a change (`guidelines/overview.md`).
- Prefer shared primitives when generalizing product-specific Page cards.

## Before a PR

- [ ] `python3 scripts/design-preview.py --no-open` succeeds
- [ ] Color / size / motion checks, `scripts/check-docs.py`, `scripts/vendor-tokens.sh --check` and `swift test` pass
- [ ] Light and dark still work when the change is theme-sensitive
- [ ] No secrets or `.env` files
- [ ] `ARCHITECTURE.md` / `README.md` updated if you moved a public path

## License

By contributing, you agree your contributions are licensed under the Apache License 2.0.
