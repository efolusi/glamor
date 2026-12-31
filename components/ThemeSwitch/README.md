# ThemeSwitch

**Scope:** general, for any app.

One glass button that moves the app between light and dark: a moon in light, a sun in dark. macOS. In Swift: `ThemeSwitch(appearance: $appearance, words: .current)`.

**Provide:** a binding to an `Appearance`, and the words. `ThemeSwitchWords.current` follows the person's language; pass your own `ThemeSwitchWords(toDark:toLight:)` for another one.

- The switch changes only the binding. Your app keeps the choice and applies it, for example with `.preferredColorScheme(appearance.scheme)` at the root.
- Before macOS 26, and with Reduce Transparency or Increase Contrast, it is drawn as a compact secondary button instead of glass.
- There is no third "System" choice. On a first launch `Appearance.start(stored:deviceIsDark:)` gives the device's theme, and later the choice you stored.
- **VoiceOver** and the tooltip say what a press will do: "Switch to dark theme" in light, "Switch to light theme" in dark.
