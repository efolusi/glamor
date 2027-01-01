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
| States | `EmptyState`, `Banner`, `ErrorBanner`, `ProgressBar`, `BusyLine`, `Skeleton`, the delayed spinner and loading timing, `StatusDot` | `FailureLine`, `ListSkeleton`, `StatusDot`, `SeverityMark`, `DelayedSpinner`, `DelayedProgress` |
| Feel | `FocusRing`, hover grounds, motion that honours Reduce Motion | `GHaptic`, motion that honours Reduce Motion |
| On both | `DisplayText`, `SidebarCount`, `PlanMark` (Pro and Soon), Glamor's own words in English and Indonesian | |

An iPhone or iPad screen that needs a part only the Mac has today asks for it first (rule 2): open an issue at [github.com/efolusi/glamor/issues](https://github.com/efolusi/glamor/issues) that names the part and the screen; it is listed under [iOS parts asked for](../ROADMAP.md#ios-parts-asked-for). The iOS part comes into Glamor in the order of demand, then the app uses it.

Not in Glamor, kept by the app: the product's logo and brand art, product-only views (for example a terminal and its colours), and business logic. A part two apps both need goes into Glamor first, then both use it.

## Setup

- **Fonts:** Glamor's parts draw their text in the system font and need no font setup. The Mac app's own text uses the brand fonts, which the app ships in its own bundle with their SIL OFL texts and registers when it starts: Figtree (text), JetBrains Mono (code), Bricolage Grotesque (page titles only). Glamor does not bundle font files. The steps and the registration code are in the README, section "Fonts". The system font stays where the platform draws text itself (menus, alerts, the title bar).
- **Theme:** Glamor follows the system appearance. On the Mac, `ThemeSwitch` and `Appearance` let the person choose light or dark and keep it; on iPhone and iPad the system setting decides.
- **Accent:** a product with its own accent sets `.accentTheme(AccentTheme(lightHex:darkHex:))` once at the app root; every Glamor part follows it. Without it the accent is copper. See the README, section "A product's own accent".
- **Tokens:** nothing to install. Glamor vendors them from design-tokens; an app never reads design-tokens directly.
- **Language:** to get Glamor's words in Indonesian, the app offers Indonesian itself (`id.lproj` or `CFBundleLocalizations`). See the README, section Language.

## Rules for an app

- No hand-drawn copy of a Glamor part, and no local token values (colours, sizes, durations): read `G`.
- A missing part or state: open an issue for it in this repository; the app waits or uses the nearest Glamor part, it does not invent one.
- A native render or snapshot run can open a window on the screen: run it only where that is allowed.
