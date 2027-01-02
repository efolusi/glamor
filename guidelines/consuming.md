# Consuming Glamor

For an Apple app (macOS, iPhone, iPad) that takes its native UI from Glamor. One page, read before the first view.

**Two rules first:**

1. **Pin an exact tag, never a commit.** `.package(url: "https://github.com/efolusi/glamor", exact: "0.11.0")`. Code on `main` after the newest tag is not released.
2. **A part two apps need goes into Glamor first.** An app never hand-draws a Glamor part or keeps its own token values; a missing part is asked for, then used.

## Pin it

```swift
.package(url: "https://github.com/efolusi/glamor", exact: "0.11.0"),
```

- Pin an exact tag, never a branch or a range. The newest tag and what changed are in [CHANGELOG.md](../CHANGELOG.md).
- Add `"Glamor"` to the target's dependencies and `import Glamor`.
- One product: the library `Glamor`. Platforms: macOS 15 and iOS 18 or later. iPad is the iOS target with size classes.
- A tag is cut only after the release gate passes, the window check on a real Mac included. Code on `main` after the newest tag is not released: do not depend on a commit.

## What Glamor owns

Use these; do not draw your own. Most parts are Mac parts today; iPhone and iPad have a smaller set. The platform of every public symbol is in [public-api.txt](../public-api.txt) (`[os(macOS)]`, `[os(iOS)]`, or none for both).

| Area | Mac (macOS) | iPhone and iPad (iOS) |
|---|---|---|
| Tokens | `G` (colours, spacing, radius, type, motion, shadows, opacity); light, dark and Increase Contrast | `G`, the same names, sized for touch |
| Shell | `Sidebar`, `SidebarColumn`, `SidebarRail`, `SidebarSection`, `SidebarItem`, `SidebarSearch`, `SplitDivider`, `WindowDragArea`, `SheetLayout`, `Page`, `PageSection` | `SidebarItem` |
| Controls | `SegmentedControl`, `ThemeSwitch`, `SearchBar`, `FilterField`, `TextFieldBox`, `FieldBox`, `MenuPicker`, `MoreMenu`, `ToggleCard`, `Switch`, `LiveSwitch` with `LivePausedLine`, `Checkbox`, `CopyButton`, `LinkButton`, `UnderlineTabs`, the button styles and the glass main action | `Switch`, `LiveSwitch` with `LivePausedLine`, `Checkbox` |
| Lists and content | `ListRow`, `CardList`, `DataTable`, `InfoRow`, `ChipRow`, `IconTile`, `ProtectedMark`, `VerdictPill`, `FoldChip`, `DetailPanel`, `BackLink`, `DecisionChain`, `ParentChain`, `ExplainBox`, `CheckList`, `FormHeader`, `ProfileCard`, `HoverCard`, `SectionTitle`, `OutputText`, `ShortcutBadge` | `IconTile`, `ProtectedMark`, `VerdictPill`, `FoldChip`, `DetailPanel`, `BackLink`, `DecisionChain`, `ParentChain`, `ExplainBox`, `CheckList`, `FormHeader` |
| States | `EmptyState`, `Banner`, `ErrorBanner`, `ProgressBar`, `BusyLine`, `Skeleton`, `DelayedProgress` and the loading timing, `StatusDot` | `FailureLine`, `ListSkeleton`, `StatusDot`, `SeverityMark`, `DelayedSpinner`, `DelayedProgress` |
| Feel | `FocusRing`, hover grounds, motion that honours Reduce Motion | `GHaptic`, motion that honours Reduce Motion |
| On both | `IsometricScene`, `DisplayText`, `SidebarCount`, `PlanMark` (Pro and Soon), Glamor's own words in English and Indonesian | |

### Parts without a page of their own

Every other part in the table, and every other public view, has its page at `components/<Name>/README.md`.

| Part | Where it is described |
|---|---|
| `DelayedLoading` | Shows a spinner or a skeleton only when the work takes long: [Skeleton](../components/Skeleton/README.md) |
| `DetailCopyField` | A field of a detail panel with a Copy button: [DetailPanel](../components/DetailPanel/README.md) |
| `DetailDivider` | Parts the groups of a detail panel: [DetailPanel](../components/DetailPanel/README.md) |
| `DetailField` | One labelled value of a detail panel: [DetailPanel](../components/DetailPanel/README.md) |
| `DetailFields` | Holds the fields of a detail panel: [DetailPanel](../components/DetailPanel/README.md) |
| `DisplayText` | It draws nothing. `DisplayText.clean(text)` makes a server's output safe to show: it removes terminal escape codes, control characters and characters that reverse the reading direction. `DisplayText.line(text)` does the same for a name and keeps it on one line |
| `FieldBox` | With the field it frames: [TextFieldBox](../components/TextFieldBox/README.md) |
| `FormField` | The label and the help line around a field: [TextField](../components/TextField/README.md) |
| `G` | The tokens, a set of values: [overview.md](overview.md#in-swift), and the motion ones in [MotionSpec](../components/MotionSpec/README.md) |
| `GHaptic` | It draws nothing. `.gHaptic(.success, trigger: saves)` plays on iPhone each time the value changes, and does nothing elsewhere. When to use one: [overview.md](overview.md#motion), rule 10 |
| `HeldLoading` | Holds a busy view of your own for the spinner times: [BusyLine](../components/BusyLine/README.md) |
| `ListSectionLabel` | The name of a group in a side list: [ListRow](../components/ListRow/README.md) |
| `LivePausedLine` | The words of a paused live switch, under the section's title: [LiveSwitch](../components/LiveSwitch/README.md) |
| `Page` | With the sections it scrolls: [PageSection](../components/PageSection/README.md) |
| `PlanMark` | With the pill that draws it: [Pill](../components/Pill/README.md#marks-pro-and-soon) |
| `PressedReader` | Tells the label of a button that it is pressed, so it can draw its own fill: [HoverCard](../components/HoverCard/README.md) |
| `ReadingCaption` | The spinner and caption of a wait, without the timing: [ReadingLine](../components/ReadingLine/README.md) |
| `RowHighlight` | The highlight of a row that takes its own clicks: [ListRow](../components/ListRow/README.md) |
| `RunSymbol` | A check's or a run's state in one 16 slot, spinner then check or cross: [ToolCall](../components/ToolCall/README.md) |
| `SheetLayout` | With the sheet it lays out: [Sheet](../components/Sheet/README.md) |
| `SidebarColumn` | With the rail it stands beside: [SidebarRail](../components/SidebarRail/README.md) |
| `SidebarCount` | With the row that shows it: [SidebarItem](../components/SidebarItem/README.md) |
| `SideListStack` | Stacks the rows of a side list: [ListRow](../components/ListRow/README.md) |
| `SpinnerSlot` | The 16 square that keeps the room of a spinner: [BusyLine](../components/BusyLine/README.md) |
| `SplitHandle` | The look of a divider in one state, for a gallery: [SplitDivider](../components/SplitDivider/README.md) |
| `TableReadout` | Which rows of a long table are in view: [DataTable](../components/DataTable/README.md) |
| `WindowDragArea` | It draws nothing. `.background(WindowDragArea())` lets the person drag the window by that area and zoom it with a double-click, as by a title bar |

An iPhone or iPad screen that needs a part only the Mac has today asks for it first (rule 2): open an issue at [github.com/efolusi/glamor/issues](https://github.com/efolusi/glamor/issues) that names the part and the screen; it is listed under [iOS parts asked for](../ROADMAP.md#ios-parts-asked-for). The iOS part comes into Glamor in the order of demand, then the app uses it.

Not in Glamor, kept by the app: the product's logo and brand art, product-only views (for example a terminal and its colours), and business logic. A part two apps both need goes into Glamor first, then both use it.

## Setup

There is nothing to do for the tokens: Glamor vendors them from design-tokens, and an app never reads design-tokens directly.

### Fonts

Glamor's parts need no font setup: their text styles (`G.Font`, `textStyle`) draw in the system font. The brand type is for your app's own text (Figtree for text, JetBrains Mono for code, Bricolage Grotesque on page titles only; [overview.md](overview.md#type)). Glamor ships no font files, so the app does three things:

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

In a Swift package target, pass `Bundle.module` instead of `.main`.

The system font stays where the platform draws text itself (menus, alerts, the title bar).

### Theme

Glamor follows the system appearance. On the Mac, `ThemeSwitch` and `Appearance` let the person choose light or dark and keep it (see [ThemeSwitch](../components/ThemeSwitch/README.md)); on iPhone and iPad the system setting decides.

### Accent

Glamor draws in the Efolusi copper. A product with its own accent sets it once, at the app root:

```swift
let olive = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!

WindowGroup { ContentView().accentTheme(olive) }
```

Every Glamor part then takes the accent family from it in light and dark: the fill, hover and pressed, `edge` (controls, 3:1), `text` (words, 4.5:1), `subtle` and `subtleFg`, the focus ring and the label on the fill. The family is worked out as design-tokens works out `--accent` on the web (its `docs/consumers.md`, "The accent family"); the Increase contrast edge takes the copper's fixed lightness in the theme's own hue, so no copper value shows in another theme. Your own views read it with `@Environment(\.accentTheme) private var accent`, then `accent.edge`, `accent.text` and so on. `AccentThemeTests` checks the copper and the olive on every ground. The gallery shows the olive with `swift run GlamorGallery --accent olive`.

### Language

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

## Glass when the window is not key

On macOS 26, system glass loses its tint when its window is not the key window. The glass main action, the segmented control and the theme switch turn grey until the window is key again. The system does this to every glass surface (`glassEffect`, `.glass`); `GlassSurface` and `GlassMainActionStyle` pass the tint in, and SwiftUI offers no setting to keep it. This is expected, not a bug.

Glamor does not work around it. A solid fill swapped in while the window is inactive would flicker on every focus change and would no longer be the system's glass. The label colour (`G.onAccent`) does not change, so the text stays readable in both states. Reduce Transparency and Increase Contrast use the solid path, which keeps its colours in every window state.

## Rules for an app

- No hand-drawn copy of a Glamor part, and no local token values (colours, sizes, durations): read `G`.
- A missing part or state: open an issue for it in this repository; the app waits or uses the nearest Glamor part, it does not invent one.
- A native render or snapshot run can open a window on the screen: run it only where that is allowed.
