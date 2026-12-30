# Glamor

Glamor is the SwiftUI design system for Mac, iPhone and iPad apps, by [Efolusi](https://efolusi.com): one Swift package with the tokens, components and words an Apple app draws with.

[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-7A4E2B.svg)](LICENSE)

## What works today

| Platform | What ships |
|---|---|
| macOS 15 or later | The full set: tokens (`G`), the sidebar shell, controls, lists, states, focus and hover, warm glass with a solid path for Reduce Transparency and Increase Contrast |
| iOS 18 or later (iPhone and iPad) | The tokens (`G`, sized for touch), `SidebarItem`, `IconTile`, `StatusDot`, the failure, skeleton, spinner and progress states, and haptics, among others |

Most parts are Mac only. The platform of every public symbol is in [public-api.txt](public-api.txt), and the part-by-part table is in [guidelines/consuming.md](guidelines/consuming.md#what-glamor-owns). Glamor's own words (VoiceOver names, tooltips, defaults) ship in English and Indonesian.

## What's here

| Path | What it is |
|---|---|
| `tokens.json` | The tokens the HTML preview cards read (color, type, space, motion); Swift reads the values vendored from Design Tokens in `Sources/Glamor/Generated/` |
| `assets/` | Brand files: `glamor.svg`, the logo (one colour, shape only; paint it through a CSS mask). The same file is `public/glamor.svg` on efolusi.com. The marks of all Efolusi products come from `efolusi/efolusi` (`public/<product>.svg`) |
| `components/` | Flat HTML preview cards (`components/<Name>/`) |
| `guidelines/` | Overview, iconography, ecosystem, quality review, and [consuming.md](guidelines/consuming.md) for an app that uses Glamor |
| `Package.swift` | The `Glamor` library for macOS 15 and iOS 18 |
| `Sources/Glamor/` | SwiftUI tokens (`G`) and components: `macOS/`, `iOS/`, `Places/` (the place registry: one list for the sidebar, ⌘K and the phone tabs; Foundation only, the app holds the data), `Text/`, `Decor/` (backdrops), `Haptics/`; `Resources/Localizable.xcstrings` holds the words the library says itself, in English and Indonesian (`scripts/generate-strings.py` writes the `.lproj` files the target ships) |
| `Tests/` | `GlamorTests` (`swift test`) and `Consumer/`, a small Mac app that depends on Glamor by path; the release gate builds it on the candidate |
| `scripts/` | Preview build, color / size / motion checks, the window checks (`check-window.sh`), the consumer build (`check-consumer.sh`) and the release gate (`release-gate.sh`) |

## Principles

- Neutrals carry the interface; color is for status only.
- One primary action per screen.
- Tokens only: no literal colors or sizes in product views.
- SF Symbols by name; no custom icon set.
- Motion only when it explains a change.
- Same words and status meanings on every platform.
- Every word the library says itself (a VoiceOver name, a tooltip, the default of a text argument) comes from the String Catalog in `en` and `id`. A word a caller owns (a title, a placeholder, `ThemeSwitchWords`) is passed in by the caller; `ThemeSwitchWords.current` reads the catalog.

## Ecosystem

| Repo | Role |
|---|---|
| [Design Tokens](https://github.com/efolusi/design-tokens) | Shared tokens |
| [Meridian](https://github.com/efolusi/meridian) | Web (React, CSS, CDN) |
| **Glamor** (this repo) | Native / SwiftUI |

See [guidelines/ecosystem.md](guidelines/ecosystem.md) and [ARCHITECTURE.md](ARCHITECTURE.md).

## Use it

Add Glamor to `Package.swift`, pinned to a tag:

```swift
.package(url: "https://github.com/efolusi/glamor", exact: "0.10.0"),
```

Then add `"Glamor"` to your target's dependencies and `import Glamor`. The smallest Mac app that draws one Glamor part, a primary button on the window ground:

```swift
import Glamor
import SwiftUI

@main
struct HelloApp: App {
    var body: some Scene {
        WindowGroup {
            Button("Send") {}
                .primaryButton()
                .padding(G.Space.s24)
                .background(G.window)
        }
    }
}
```

Most parts, `primaryButton` among them, are Mac only today; the iOS list is in [guidelines/consuming.md](guidelines/consuming.md).

### Fonts

Glamor's parts need no font setup: their text styles (`G.Font`, `textStyle`) draw in the system font. The brand type is for your app's own text (Figtree for text, JetBrains Mono for code, Bricolage Grotesque on page titles only; [guidelines/overview.md](guidelines/overview.md)). Glamor ships no font files, so the app does three things:

1. Download the three families (all under the SIL Open Font License) and put the font files in a `Fonts` folder of the app target, with their licence texts.
2. Copy that folder into the app bundle as a resource (in `Package.swift`: `resources: [.copy("Fonts")]`; in Xcode: add it as a folder reference).
3. Register the files once, when the app starts:

```swift
import CoreText
import Foundation

enum BrandFonts {
    /// Registers every font file in the bundle's Fonts folder for this process.
    static func register(from bundle: Bundle = .main) {
        let urls = ["ttf", "otf"].flatMap { bundle.urls(forResourcesWithExtension: $0, subdirectory: "Fonts") ?? [] }
        CTFontManagerRegisterFontsForURLs(urls as CFArray, .process, nil)
    }
}

// In your App: init() { BrandFonts.register() }
```

In a Swift package target, pass `Bundle.module` instead of `.main`. The full setup (fonts, theme, language, accent) is in [guidelines/consuming.md](guidelines/consuming.md), section "Setup".

### A bigger sample

A Mac window with a sidebar and a primary button, from the consumer app the release gate builds (`Tests/Consumer`):

```swift
import Glamor
import SwiftUI

struct MailView: View {
    @State private var width = G.Width.sidebar
    @State private var selected = "inbox"

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(width: $width, onHide: {}) {
                Text(verbatim: "Mail").textStyle(.titleS).foregroundStyle(G.text)
            } content: {
                SidebarSection("Mail", id: "mail") {
                    SidebarItem("Inbox", symbol: "tray", isSelected: selected == "inbox") { selected = "inbox" }
                    SidebarItem("Sent", symbol: "paperplane", isSelected: selected == "sent") { selected = "sent" }
                }
            } footer: {
                SidebarItem("Settings", symbol: "gearshape", isSelected: selected == "settings") { selected = "settings" }
            }
            VStack(alignment: .leading, spacing: G.Space.s12) {
                Button("Send") {}.primaryButton(shortcut: "⌘↩")
                Button("Cancel") {}.secondaryButton()
            }
            .padding(G.Space.s24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(G.window)
        }
    }
}
```

### A product's own accent

Glamor draws in the Efolusi copper. A product with its own accent sets it once, at the app root:

```swift
let olive = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!

WindowGroup { ContentView().accentTheme(olive) }
```

Every Glamor part then takes the accent family from it in light and dark: the fill, hover and pressed, `edge` (controls, 3:1), `text` (words, 4.5:1), `subtle` and `subtleFg`, the focus ring and the label on the fill. The family is worked out as design-tokens works out `--accent` on the web (its docs/consumers.md, "The accent family"); the Increase contrast edge takes the copper's fixed lightness in the theme's own hue, so no copper value shows in another theme. Your own views read it with `@Environment(\.accentTheme) private var accent`, then `accent.edge`, `accent.text` and so on. `AccentThemeTests` checks the copper and the olive on every ground. The gallery shows the olive with `swift run GlamorGallery --accent olive`.

What Glamor owns, what an app keeps and the setup (fonts, theme, language, accent): [guidelines/consuming.md](guidelines/consuming.md). The newest tag and what changed are in [CHANGELOG.md](CHANGELOG.md).

## Language

The words Glamor says itself (VoiceOver names, tooltips, the Copied announcement, the defaults of `label`, `help` and `allTitle`) live in the String Catalog `Sources/Glamor/Resources/Localizable.xcstrings`, in English (`en`) and Indonesian (`id`). Words your app owns (titles, placeholders, `ThemeSwitchWords`) are passed in by your app.

Your app does not pass a language. Glamor takes the first match, in this order:

1. Your app's languages, ordered for the person (`Bundle.main.preferredLocalizations`). An app in English only stays English on a Mac or iPhone set to Indonesian, so Glamor's words match the app's own.
2. The person's language list (`Locale.preferredLanguages`), when your app has neither English nor Indonesian (an app in French only) or no languages of its own (the gallery under `swift run`).
3. English.

- An app that wants Glamor in Indonesian must offer Indonesian itself: ship an `id.lproj` (a String Catalog with Indonesian makes one) or list `id` in `CFBundleLocalizations`. An app that offers English and not Indonesian always gets English.
- The person picks among your app's languages with the system list, or with the language they set for your app in Settings.
- For a test or a screenshot, start the app with `-AppleLanguages "(id)"`.
- `ThemeSwitchWords.current` gives the theme switch's words in that same language; `.english` and `.indonesian` fix one.
- Glamor reads the language from the process (`Bundle.main`, `Locale.preferredLanguages`) when it builds a word, never from SwiftUI's environment, so `.environment(\.locale, Locale(identifier: "id"))` in a preview does not change Glamor's words. A preview follows the process that hosts it, by the same three steps; to see Glamor's Indonesian in an app that offers it, run the app with `-AppleLanguages "(id)"` or set the Mac's language to Indonesian.

## Preview

```bash
python3 scripts/design-preview.py
```

Opens `build/design-preview/index.html` (gitignored). Cards live under `components/`. The script loads React 18.3.1 from jsDelivr and needs the network.

## Window checks

```bash
scripts/check-window.sh            # --strict also fails on UNPROVEN lines
```

A product's accent theme, in a short run of three windows (four with `--increase-contrast`, about a minute): the components scene's strings in light and the named parts' ring check in light and dark, each ring window saved whole as `components-<accent>-<mode>-full.png`:

```bash
scripts/check-window.sh --accent olive --only-ring "Send reports" --only-ring "Auto update" --increase-contrast
```

The same accent on the named parts of another scene with a ring mode: `--accent olive --scene sidebar-a --only-ring "Home"`.

Pictures of any scene in a theme, in three windows (about a minute): light, dark and dark with the Increase contrast colours, each saved whole as `<scene>-<accent>-<mode>-full.png`. It needs no ring and no focusable part, so a scene of marks only works. For a theme other than copper each picture fails when a pixel is near a copper accent value. `--pictures` goes with no `--only-ring`, `--strings` or `--increase-contrast`; a wrong combination exits 2:

```bash
scripts/check-window.sh --scene marks --accent olive --pictures
```

Runs `GlamorGallery` on a Mac with macOS 26 and checks the real window, with no person at the keyboard. It
captures only that window (`screencapture -l <window id>`) and reads the accessibility tree and key events of its PID.

| Check | How | Needs |
|---|---|---|
| Search placeholder 4.5:1, Deploy label on its glass fill 4.5:1, unfocused search edge 3:1, switch-on track 3:1 | pixels of the capture, in light, dark and with the Increase contrast colours | Screen Recording |
| Label-to-icon gap on the "Daily" menu button | ink gap in pixels against 8 pt times the backing scale | Screen Recording |
| VoiceOver strings, role, selected state, value, target size (a small switch: spacing to the nearest target, 24 pt), `AXPress` | accessibility tree | Accessibility |
| The theme switch is named "Switch to light theme" after the toggle; the search field gets a button named "Clear the search" after typing; the unlabelled spinner is named "Working" | accessibility tree, after the presses | Accessibility |
| The title of a sheet (the gallery opens one with `--open-sheet`) is read as a heading | accessibility tree, in its own run | Accessibility |
| Tab order, Space and Return | key events to the gallery's PID | Accessibility |

The gallery shows one scene per run (`--scene <name>`), and the script keeps one list of controls per scene (`scenes` in `scripts/window/WindowCheck.swift`).

A release that changes a label, a role or a control also needs a spot check by ear with VoiceOver on the changed control. A release that changes only colours needs this script and nothing more.

Light and dark are the gallery's own `--appearance` argument, and the gallery runs in English (`-AppleLanguages '(en)'`) on a Mac set to any language. The script never changes a system setting. It
cannot set SwiftUI's `accessibilityReduceTransparency` or `colorSchemeContrast` (read-only environment values), so
the solid (non-glass) path is not drawn in a window; the Increase contrast colours are. Tab reaches buttons only
with System Settings › Keyboard › Keyboard navigation on; with it off the Tab order and Space/Return on buttons
print `UNPROVEN`. Exit 0: nothing failed. Exit 1: a check failed. Exit 2: it could not run. Screenshots and tables
go to `GLAMOR_WINDOW_OUT` (default `.build/window-check`). Run it with the Mac idle: one gallery window opens per scenario.

## Release gate

```bash
scripts/release-gate.sh            # --strict also fails on UNPROVEN window lines
```

Runs what CI runs (vendored tokens, colour, size and motion checks, `swift test`, the generic iOS build, the iOS tests on a simulator), then
`scripts/check-consumer.sh` (builds `Tests/Consumer`, a small Mac app that depends on Glamor by path and uses only its public API,
and runs its self-check), then `scripts/check-window.sh`. Every step runs; each prints `PASS` or `FAIL`, and the window check adds its own
`PASS`, `FAIL` and `UNPROVEN` counts. The release report, `release-report.md` in `GLAMOR_GATE_OUT`, lists the candidate commit, every step and the consumer build's result line. The window check needs a logged-in macOS 26 session with Accessibility and
Screen Recording permission, so CI does not run it: run the gate on a Mac before a tag, with the 1-minute load
(`uptime`) under 10. Logs go to `GLAMOR_GATE_OUT` (default `.build/release-gate`).

## Glass when the window is not key

On macOS 26, system glass loses its tint when its window is not the key window. The copper Deploy button, the segmented control and the theme switch turn grey until the window is key again. The system does this to every glass surface (`glassEffect`, `.glass`); `GlassSurface` and `GlassMainActionStyle` pass the tint in, and SwiftUI offers no setting to keep it. This is expected, not a bug.

Glamor does not work around it. A solid fill swapped in while the window is inactive would flicker on every focus change and would no longer be the system's glass. The label colour (`G.onAccent`) does not change, so the text stays readable in both states. Reduce Transparency and Increase Contrast use the solid path, which keeps its colours in every window state.

## Known limits in v0.10.0 (not machine-proven)

The release gate (`scripts/release-gate.sh`) runs `scripts/check-window.sh`, which proves Tab order and Space on every button with Keyboard navigation on (it stops at once with one line when that is off). The rows below are what it does not prove. Each row says what was proven instead.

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
| The verdict scene in a product accent theme (olive) | `VerdictPillTests` (contrast of the word on its ground in all four modes, copper and olive). The window pictures exist, but the copper scan flags the Denied pill's danger colour in dark as copper (#239), so the olive window run is not clean yet |
| `SidebarSearch` typing | Not built: it is a button that opens the app's own command palette; nothing filters the sidebar |
| Indonesian in a window | `LocalisationTests`: every catalog string has `en` and `id` with the same placeholders, the shipped `.lproj` files equal the catalog, and the language falls back to English. The window check reads the English names |

## Documentation and links

- [guidelines/README.md](guidelines/README.md): the guide for an app that uses Glamor, the layout rules, iconography and the ecosystem
- [CHANGELOG.md](CHANGELOG.md): what each release changed
- [efolusi.com](https://efolusi.com): every Efolusi product

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) says how to change a part and which checks to run. Report a vulnerability privately, as [SECURITY.md](SECURITY.md) says; never in a public issue. Questions: [SUPPORT.md](SUPPORT.md).

**Minimum release age: 14 days.** A new outside dependency, or a version raise of one, is taken only when that release is at least 14 days old. This repository has no JavaScript package manager to enforce it, so it is followed by hand; a newer security fix is taken with its own note in the pull request.

## Licence

Apache License 2.0. See [LICENSE](LICENSE).
