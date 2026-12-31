# Agent notes for Glamor

Glamor is one SwiftUI library for macOS 15 and iOS 18 and later. Values come from design-tokens, words from a String Catalog, and `components/` holds an HTML card per part. To build an app with Glamor instead of changing it, read [SKILL.md](SKILL.md).

## Before you change something

| You are about to | Read |
|---|---|
| Change a part or how it looks | Its card in `components/<Name>/README.md`, then [guidelines/overview.md](guidelines/overview.md) |
| Move something, or choose where a file goes | [ARCHITECTURE.md](ARCHITECTURE.md): the one list of folders, and which files are generated |
| Change a colour, a size or a duration | [design-tokens](https://github.com/efolusi/design-tokens). A shared value is changed there, never here |
| Choose a symbol | [guidelines/iconography.md](guidelines/iconography.md) |
| Run the checks, or open a pull request | [CONTRIBUTING.md](CONTRIBUTING.md) |
| Report a vulnerability | [SECURITY.md](SECURITY.md); never a public issue |

## Traps

- **Two platforms, one name.** A part can exist twice, in `Sources/Glamor/macOS/` and in `Sources/Glamor/iOS/` (`*+iOS.swift`), with different inits. The end of each line in `public-api.txt` says which platform has a symbol. `swift test` on a Mac does not compile the iOS files; `scripts/test-ios.sh` does.
- **Public API.** After a public symbol changes, run `scripts/public-api.py` and add an entry to `CHANGELOG.md`; CI fails without both.
- **Tokens only.** A view reads `G`. A literal colour, size, curve or duration fails `scripts/check-colors.sh`, `scripts/check-sizes.sh` or `scripts/check-motion.sh`.
- **Words.** A word the library says itself goes into `Sources/Glamor/Resources/Localizable.xcstrings` in English and Indonesian; then run `scripts/generate-strings.py`. A word the caller owns is an argument.
- **Focus.** A `ButtonStyle` cannot read the focus of its button. Use the modifiers (`primaryButton()`, `rowButton()`, `plainFocusButton()`), which feed it; do not apply a style by hand.
- **Generated files.** Never edit `Sources/Glamor/Generated/`, the `.lproj` files or `public-api.txt` by hand.
- **Tests that read source text.** Some tests look for a line in a Swift file. When one fails after a refactor, check that the behaviour still holds before you change the test.
- **Windows.** `swift run GlamorGallery` and `scripts/check-window.sh` open windows on the screen of whoever runs them, and the window check needs an idle Mac. Ask first.
- **Pictures.** A change that moves pixels on purpose needs new baselines (`Tests/GlamorTests/Baselines/README.md`). CI uploads pictures of the newest parts as the artifact `review-shots`.

## Done means

The checks in [CONTRIBUTING.md](CONTRIBUTING.md#local-checks) pass, or you say which ones you did not run. A new part has a card with its **Scope** line, a test of what it does, and light, dark and Increase Contrast looked at. Leave tags and releases to a maintainer.
