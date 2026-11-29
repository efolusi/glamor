# Snapshot baselines

PNGs of the gallery scenes that `SnapshotTests` (macOS) and `SnapshotTestsIOS` (iOS) render, kept here so a run can compare a new render with them (GL83). The comparison is `SnapshotBaseline` in `Tests/GlamorTests/SnapshotBaseline.swift`; `scripts/release-gate.sh` runs it as its step `snapshots`.

## Files

`<system>-<scene>-<mode>-<width>.png`, for example `mac-kit-dark-phone.png`.

| Part | Values |
|---|---|
| system | `mac`, `ios` |
| scene | `kit` (a list with a selected and a focused row, two buttons, the Pro, Soon and Up marks, three progress bars), `marks` (the Pro and Soon marks on the window and on a card); `gallery` on iOS (icon tiles, status dots, pills, severity marks) |
| mode | `light`, `dark` |
| width | `phone` (390 points), `desktop` (960 points, Mac), `tablet` (820 points, iPad, iOS) |

Eight Mac files (144 KB in all, the largest 25 KB) and four iOS files (130 KB in all, the largest 37 KB). The Mac scenes are drawn at one pixel to a point, the iOS scenes at two. Together 274 KB: there is no budget for the repository's size (`scripts/check-budget.sh` limits the library and the web bundle only), so keep the PNGs this small: no more scenes at two pixels to a point on the Mac.

## What a baseline covers, and what it leaves out

The scenes are drawn with SwiftUI's `ImageRenderer`: no window, no display needed, the same on a Mac that nobody is logged in to. `ImageRenderer` cannot draw some controls, and a baseline must not hold its error picture. So the scenes leave these four out (chosen over masking a rectangle: nothing to keep in step, and the pictures show only what is really drawn):

| Left out of the `kit` scene | What `ImageRenderer` did with it |
|---|---|
| Search field (`SearchBar`) | Its yellow "cannot draw this" bar with a no-entry sign, in every render |
| Deploy glass button (`glassMainAction`) | Drawn in some renders, an empty box or nothing in others |
| Segmented control (`SegmentedControl`) | The same |
| Theme switch (`ThemeSwitch`) | The same |

The last three came out blank when they were the first thing rendered in the process, so a baseline that held them depended on the order the cases ran in. Nothing tests how those four look in a picture (`glamor/gaps.md` GL100). The window check (`scripts/check-window.sh`) reads their words, Tab order and contrast in a real window. An `NSWindow` that is never ordered in does not draw them either (tried on 2026-11-29: the controls came out empty and the search field as a bare outline).

Every picture in this folder was opened and looked at when it was recorded; do the same after each `--record`.

## Compare

```
scripts/check-snapshots.sh              # the Mac scenes (a step of scripts/release-gate.sh)
scripts/check-snapshots.sh --ios        # the iOS scenes, on a simulator
```

A failure leaves the new PNG and a diff PNG (red where pixels differ) in `.build/snapshot-failures`. Look at both before you decide: the change is either a bug or the new look.

## Regenerate

```
scripts/check-snapshots.sh --record          # Mac
scripts/check-snapshots.sh --ios --record    # iOS (a simulator, see below)
git diff --stat Tests/GlamorTests/Baselines  # which files moved
```

Do it only after a change that moves pixels on purpose. Open each changed PNG, check that only the intended thing moved, and commit the PNGs with the change and a line in `CHANGELOG.md`. Never record to make a failing comparison pass without looking at the diff.

Record on the Mac and Xcode the release gate runs on. Baselines recorded on another macOS or Swift version can differ in text edges (see the threshold below).

## The threshold

A pixel counts as different when one of its red, green, blue or alpha values is more than 8 of 255 away from the baseline's. The comparison fails when more than 0.2% of the pixels differ, or when the image size changed.

- Measured on 2026-11-29 on macOS 27.2 with Swift 6.4.2, and for iOS on the iPhone 18 Pro simulator with iOS 27.2: two renders of every scene on the same machine differ in no pixel over the 8 steps; the largest step found is 1 of 255 on the Mac and 0 on iOS (anti-aliasing and gamma rounding). So 8 steps leaves a margin of eight times the noise that was measured.
- 8 steps is also well below a real change: a token colour moves a flat area by far more than 8 steps, and a missing ring, a moved edge or a changed word flips pixels from the background to the ink, a step of 100 or more.
- 0.2% (some 260 pixels of the 132,210 in `mac-kit-light-phone`, some 160 of `mac-marks-light-phone`) lets a text edge shift by a pixel after an OS update without a red gate, and fails a moved row, a lost ring or a changed block of colour. A change smaller than about 260 pixels passes: the unit tests and the window check carry those.
- What was not measured: another macOS or Swift version. CI's runner has macOS 26 and Swift 6.3.3; whether its text edges stay within 8 steps is not known. That is why CI does not compare. To move the comparison into CI: record on the runner (upload the rendered PNGs as an artifact from a run with `GLAMOR_SNAPSHOT_RECORD=1`), compare with the numbers it prints, and only then add the step.
- Mutation check, 2026-11-29: with `mac-kit-light-phone.png` replaced by the dark baseline, the comparison fails (171,344 of 172,770 pixels differ, largest step 255), writes the rendered PNG and the diff PNG to `.build/snapshot-failures` and exits 1; the other seven scenes still pass.

## iOS

`scripts/check-snapshots.sh --ios` boots a simulator (`GLAMOR_SIMULATOR`, default the first iPhone) and runs `SnapshotTestsIOS` with the switch passed through `SIMCTL_CHILD_`. It needs Xcode's iOS simulator runtime; a Mac without one keeps the Mac part and skips this one. The script reads the test result: iOS tests skip themselves when no switch reaches them and still exit 0, so it fails unless all four cases ran and passed. The scheme is `Glamor-Package` (the `Glamor` scheme has no test action). The iOS baselines were recorded and compared on the iPhone 18 Pro simulator, iOS 27.2; they were never compared on another simulator or on CI.
