# Glamor

Glamor is a SwiftUI design system for Mac, iPhone and iPad apps: ready-made parts, and the colours, sizes, type and motion they are drawn with. [Efolusi](https://efolusi.com) makes it for its own native apps, and any SwiftUI app can use it.

[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-7A4E2B.svg)](LICENSE) [![Newest release](https://img.shields.io/github/v/release/efolusi/glamor?color=7A4E2B&label=Release)](https://github.com/efolusi/glamor/releases)

| Mac, light | Mac, dark | iPhone |
|---|---|---|
| ![A list card with a selected and a focused row, the Save and Cancel buttons, three marks and three progress bars, in the light theme](Tests/GlamorTests/Baselines/mac-kit-light-desktop.png) | ![The same parts in the dark theme](Tests/GlamorTests/Baselines/mac-kit-dark-desktop.png) | ![Icon tiles, status dots with Running, Degraded and Stopped pills, the Pro and Soon marks, and a problem and a warning line, on iPhone](Tests/GlamorTests/Baselines/ios-gallery-light-phone.png) |

These pictures are stored test baselines, drawn by the code itself.

## Install

Glamor is a Swift package for macOS 15 and iOS 18 or later. Add it to `Package.swift`, pinned to a tag:

```swift
.package(url: "https://github.com/efolusi/glamor", exact: "0.11.0"),
```

Then add `"Glamor"` to your target's dependencies. In Xcode, choose File › Add Package Dependencies, paste the same URL and pick the rule Exact Version.

## The smallest app

A Mac app that draws one Glamor part, a primary button on the window ground:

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

`G` holds the tokens: `G.window` is a colour with a light and a dark value, `G.Space.s24` a length of 24 points.

<details>
<summary>A window with a sidebar (Mac)</summary>

Put `MailView()` in place of the button inside the `WindowGroup` above:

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

</details>

## The parts

| Platform | What you get |
|---|---|
| Mac | The full set: the sidebar and page shell, buttons and fields, lists and tables, empty, loading and error states, and glass |
| iPhone and iPad | The tokens, sized for touch, and a smaller set: `SidebarItem`, `Switch`, `Checkbox`, `DetailPanel`, status marks, loading and failure states, and haptics |

- **Every part by name and platform:** [guidelines/consuming.md](guidelines/consuming.md#what-glamor-owns). `primaryButton` in the sample above is one of the Mac parts.
- **One part in detail:** `components/<Name>/README.md`, for example [ListRow](components/ListRow/README.md), says when to use it, what to give it and what VoiceOver reads. A page that says "Not in the Swift package yet" is a design you cannot import.
- **See them run:** clone the repository and run `swift run GlamorGallery` on a Mac. It opens a window with the parts.

## Set up your app

The app above needs nothing more. These are in [guidelines/consuming.md](guidelines/consuming.md#setup) when you want them:

- [Fonts](guidelines/consuming.md#fonts): Glamor's parts use the system font; the brand fonts are for your own text.
- [Theme](guidelines/consuming.md#theme): Glamor follows the system's light and dark, and the Mac has a switch for it.
- [Accent](guidelines/consuming.md#accent): replace the copper with your product's colour, once, at the app root.
- [Language](guidelines/consuming.md#language): Glamor's own words come in English and Indonesian.

## Read on

| You want | Read |
|---|---|
| The rules for layout, words, colour, type and motion | [guidelines/overview.md](guidelines/overview.md) |
| The exact signature of a symbol, and its platform | [public-api.txt](public-api.txt) |
| What each release changed, and how to go back | [CHANGELOG.md](CHANGELOG.md) |
| A coding agent to build with Glamor | [SKILL.md](SKILL.md) |
| How Glamor relates to [Meridian](https://github.com/efolusi/meridian) (web) and [Design Tokens](https://github.com/efolusi/design-tokens) | [guidelines/ecosystem.md](guidelines/ecosystem.md) |
| What the tests do not prove, such as iOS on a device | [CONTRIBUTING.md](CONTRIBUTING.md#what-the-checks-do-not-prove) |
| Help with a problem | [SUPPORT.md](SUPPORT.md) |

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) says how to change a part, which checks to run and how a release is checked. Report a vulnerability privately, as [SECURITY.md](SECURITY.md) says; never in a public issue.

## Licence

Apache License 2.0. See [LICENSE](LICENSE).
