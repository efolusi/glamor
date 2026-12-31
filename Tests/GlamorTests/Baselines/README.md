# Snapshot baselines

PNGs of the gallery scenes that `SnapshotTests` (macOS) and `SnapshotTestsIOS` (iOS) render, kept here so a run can compare a new render with them. The comparison is `SnapshotBaseline` in `Tests/GlamorTests/SnapshotBaseline.swift`; `scripts/release-gate.sh` runs it as its step `snapshots`.

Two kinds of picture live here: the scenes drawn by `ImageRenderer` (no window, below), and the pictures of the four AppKit-drawn controls taken from a real window (section "AppKit-drawn controls").

## Files

`<system>-<scene>-<mode>-<width>.png`, for example `mac-kit-dark-phone.png`.

| Part | Values |
|---|---|
| system | `mac`, `ios` |
| scene | `kit` (a list with a selected and a focused row, two buttons, the Pro, Soon and Up marks, three progress bars), `marks` (the Pro and Soon marks on the window and on a card), `verdict` (VerdictPill on a selected, a hovered and a resting row, a cut caption, a pill with no caption); `gallery` on iOS (icon tiles, status dots, pills, severity marks) |
| mode | `light`, `dark` |
| width | `phone` (390 points), `desktop` (960 points, Mac), `tablet` (820 points, iPad, iOS) |

Twelve Mac files (208 KB in all, the largest 25 KB) and four iOS files (130 KB in all, the largest 37 KB). The Mac scenes are drawn at one pixel to a point, the iOS scenes at two. Together 274 KB, and 71 KB more for the two window pictures of the AppKit-drawn controls (the largest 38 KB): there is no budget for the repository's size (`scripts/check-budget.sh` limits the library and the web bundle only), so keep the PNGs this small: no more scenes at two pixels to a point on the Mac.

## What a baseline covers, and what it leaves out

The scenes are drawn with SwiftUI's `ImageRenderer`: no window, no display needed, the same on a Mac that nobody is logged in to. `ImageRenderer` cannot draw some controls, and a baseline must not hold its error picture. So the scenes leave these four out (chosen over masking a rectangle: nothing to keep in step, and the pictures show only what is really drawn):

| Left out of the `kit` scene | What `ImageRenderer` did with it |
|---|---|
| Search field (`SearchBar`) | Its yellow "cannot draw this" bar with a no-entry sign, in every render |
| Deploy glass button (`glassMainAction`) | Drawn in some renders, an empty box or nothing in others |
| Segmented control (`SegmentedControl`) | The same |
| Theme switch (`ThemeSwitch`) | The same |

The last three came out blank when they were the first thing rendered in the process, so a baseline that held them depended on the order the cases ran in. An `NSWindow` that is never ordered in does not draw them either (tried on 2026-11-29: the controls came out empty and the search field as a bare outline). They are pictured another way, from a real window: see the next section.

## AppKit-drawn controls

Four controls are drawn by AppKit, and only a window that is on screen draws them. The window check takes their picture (`scripts/check-window.sh`, scene `appkit`, mode `picture`) and `scripts/release-gate.sh` runs it as its step `window-check`.

| Control | In the picture |
|---|---|
| Deploy glass button (`glassMainAction`) | the copper capsule with its label |
| Segmented control (`SegmentedControl`) | Day, Week (selected), Month |
| Theme switch (`ThemeSwitch`) | the moon on the switch's box |
| Search field (`SearchBar`) | the magnifier and the placeholder, no focus ring, no caret |

| File | What it is |
|---|---|
| `mac-appkit-light.png` | the scene's content in the light appearance, 872 by 272 pixels (2 pixels to a point) |
| `mac-appkit-dark.png` | the same in the dark appearance |

How it is taken:

- The gallery shows the scene `appkit` (`Sources/GlamorGallery/Scenes/AppKitScene.swift`) in a window that is brought to the front. Nothing is focused: the scene takes keyboard focus off the Deploy button, so the picture holds no focus ring and no caret.
- The check captures the window by its id (`screencapture -l`), cuts off the title bar and a 12 point margin (the window's rounded corners), and keeps the content only.
- It takes two captures 0.7 seconds apart. They must not differ in any pixel over the tolerance (`picture-still`): a picture that moves is not a baseline. Measured on 2026-11-29: 0 of 237,184 pixels differ.
- Each control's box must hold drawing (`picture-drawn`): at least 1% of the pixels inside its outline differ from its ground. A control drawn empty is a flat box and fails. Measured: Deploy 21%, segmented control 28% (light) and 54% (dark), theme switch 7%, search field 3.5% (light) and 2.7% (dark). Mutation check: a box moved onto bare ground reads 0.00% and fails in both modes.
- The picture is compared with the baseline by the same threshold as the other scenes (more than 8 of 255 in a channel, more than 0.2% of the pixels; `picture-baseline`). A failure leaves the new picture and a diff picture (red where pixels differ) in `GLAMOR_WINDOW_OUT` (default `.build/window-check`). Mutation check, 2026-11-29: with the dark baseline stored as the light one, the light comparison fails (97.041% of the pixels differ, largest step 227 of 255) and the dark one still passes.
- A display with another pixel density gives another size. The check then prints an UNPROVEN line (not a pass, not a failure) and does not compare. Record on the display the gate runs on: a Retina display, 2 pixels to a point.

Run only this scene, or record the baselines again (open both PNGs and look before you commit):

```
GLAMOR_WINDOW_ONLY=appkit scripts/check-window.sh
GLAMOR_WINDOW_RECORD=1 GLAMOR_WINDOW_ONLY=appkit scripts/check-window.sh
```

It needs a logged-in macOS 26 session that is not locked, with Accessibility and Screen Recording permission for the app that runs it. CI does not run it. `AppKitPictureTests` runs in every `swift test` and keeps the scene, the check, the run lines, these two files and this section in step; it does not draw anything.

What the two pictures show that is wrong (found when they were first looked at, 2026-11-29): the search field's placeholder, "Search hosts", is drawn in the system's own grey, not in `G.placeholder`. Measured in the picture: 1.65:1 against the field in light and 1.18:1 in dark, under the 4.5:1 that `G.placeholder` promises. The window check's `placeholder` line did not see it: its box starts at the field's left edge and reads the magnifier icon, which is darker. The baselines hold this look as it is; when the placeholder is fixed they change on purpose and are recorded again.

Every picture in this folder was opened and looked at when it was recorded; do the same after each `--record`.

## Compare

```
scripts/check-snapshots.sh              # the Mac scenes (a step of scripts/release-gate.sh)
scripts/check-snapshots.sh --ios        # the iOS scenes, on a simulator
```

A failure leaves the new PNG and a diff PNG (red where pixels differ) in `.build/snapshot-failures`. Look at both before you decide: the change is either a bug or the new look.

## In CI

`scripts/check-snapshots.sh --against HEAD^1` renders the Mac scenes of the target branch and of the change on the same runner and compares the two, with the same threshold. Both come from one macOS and one Swift version, so a difference is the change's.

- A scene whose stored baseline is new or changed in the pull request is meant to look different: CI prints "not compared" for it. The release gate compares it with the stored file.
- A new scene with no stored baseline fails.
- A change that touches no Swift source, test or baseline renders nothing.
- The artifact `snapshots` holds the rendered PNGs and, after a failure, the diff PNGs.
- What CI does not see: these stored files being out of date, and the iOS scenes. The first is the release gate's step `snapshots`; the second runs by hand (`--ios`).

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
- What was not measured: another macOS or Swift version. CI's runner has macOS 26 and Swift 6.3.3; whether its text edges stay within 8 steps of these files is not known. So CI does not compare with these files (section "In CI").
- Mutation check, 2026-11-29: with `mac-kit-light-phone.png` replaced by the dark baseline, the comparison fails (171,344 of 172,770 pixels differ, largest step 255), writes the rendered PNG and the diff PNG to `.build/snapshot-failures` and exits 1; the other seven scenes still pass.

## iOS

`scripts/check-snapshots.sh --ios` boots a simulator (`GLAMOR_SIMULATOR`, default the first iPhone) and runs `SnapshotTestsIOS` with the switch passed through `SIMCTL_CHILD_`. It needs Xcode's iOS simulator runtime; a Mac without one keeps the Mac part and skips this one. The script reads the test result: iOS tests skip themselves when no switch reaches them and still exit 0, so it fails unless all four cases ran and passed. The scheme is `Glamor-Package` (the `Glamor` scheme has no test action). The iOS baselines were recorded and compared on the iPhone 18 Pro simulator, iOS 27.2; they were never compared on another simulator or on CI.
