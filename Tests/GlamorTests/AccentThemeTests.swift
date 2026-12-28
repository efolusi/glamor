@testable import Glamor
import SwiftUI
import Testing

/// A product's own accent (`AccentTheme`): the family follows it in light and dark, as design-tokens' `--accent`
/// family does on the web, and its contrast holds on every ground for the copper and for an olive sample.
struct AccentThemeTests {
    private typealias T = GlamorTokens.Color
    private typealias RGBA = GlamorTokens.RGBA

    static let olive = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!
    static let themes: [(String, AccentTheme)] = [("copper", .copper), ("olive", olive)]

    /// The grounds Glamor parts sit on.
    static let grounds = [T.surfacePage, T.surfaceCard, T.surfacePanel, T.surfaceSunken, T.surfaceSubtle, T.surfaceCardHover]

    /// Light, dark, light with Increase contrast, dark with Increase contrast: (dark, high).
    static let allModes = [(false, false), (true, false), (false, true), (true, true)]

    private func pick(_ pair: GlamorTokens.ColorPair, dark: Bool, high: Bool = false) -> RGBA {
        dark ? (high ? pair.increasedDark : pair.dark) : (high ? pair.increasedLight : pair.light)
    }
    private func ratio(_ a: GlamorTokens.ColorPair, _ b: GlamorTokens.ColorPair, dark: Bool, high: Bool = false) -> Double {
        AccentTheme.contrast(pick(a, dark: dark, high: high), pick(b, dark: dark, high: high))
    }

    @Test func copperIsTheDefaultAndKeepsDesignTokensValues() {
        #expect(EnvironmentValues().accentTheme == .copper)
        let f = AccentTheme.copper.family
        #expect(f.fill == T.accent && f.edge == T.accentEdge && f.text == T.accentText && f.subtleFg == T.accentSubtleFg)
        #expect(f.subtle == T.accentSubtle && f.focus == T.focusRingColor && f.onFill == T.accentContrast)
        #expect(f.hover == T.accentHover && f.pressed == T.accentActive && f.subtleBorder == T.accentSubtleBorder)
    }

    /// The Swift derivation is design-tokens' resolver: from the copper it gives design-tokens' resolved values back,
    /// to the 8-bit rounding of its hex.
    @Test func theDerivationMatchesDesignTokens() {
        let d = AccentTheme.derive(T.accent.light, T.accent.dark)
        let pairs: [(GlamorTokens.ColorPair, GlamorTokens.ColorPair, String)] = [
            (d.hover, T.accentHover, "hover"), (d.pressed, T.accentActive, "active"), (d.subtle, T.accentSubtle, "subtle"),
            (d.subtleBorder, T.accentSubtleBorder, "subtle-border"), (d.subtleFg, T.accentSubtleFg, "subtle-fg"),
            (d.text, T.accentText, "text"), (d.edge, T.accentEdge, "edge"), (d.focus, T.focusRingColor, "focus"),
            (d.onFill, T.accentContrast, "contrast"),
        ]
        for (mine, theirs, name) in pairs {
            // The edge's Increase contrast pair is the one member not derived on the web: a theme takes it in its own hue.
            let modes = name == "edge" ? [(mine.light, theirs.light), (mine.dark, theirs.dark)]
                : [(mine.light, theirs.light), (mine.dark, theirs.dark), (mine.increasedLight, theirs.increasedLight), (mine.increasedDark, theirs.increasedDark)]
            for (a, b) in modes {
                let gap = max(abs(a.red - b.red), abs(a.green - b.green), abs(a.blue - b.blue))
                #expect(gap <= 1.5 / 255, "\(name): \(a) vs \(b)")
            }
        }
    }

    @Test(arguments: AccentThemeTests.allModes) func accentTextReadsOnEveryGround(dark: Bool, high: Bool) {
        for (name, theme) in Self.themes {
            for ground in Self.grounds + [theme.family.subtle] {
                #expect(ratio(theme.family.text, ground, dark: dark, high: high) >= 4.5, "\(name) dark=\(dark) high=\(high) \(ground)")
            }
        }
    }

    @Test(arguments: AccentThemeTests.allModes) func controlsHoldThreeToOneOnEveryGround(dark: Bool, high: Bool) {
        for (name, theme) in Self.themes {
            for ground in Self.grounds + [T.surfaceTrack] {
                #expect(ratio(theme.family.edge, ground, dark: dark, high: high) >= 3, "\(name) edge dark=\(dark) high=\(high) \(ground)")
                #expect(ratio(theme.family.focus, ground, dark: dark, high: high) >= 3, "\(name) focus dark=\(dark) high=\(high) \(ground)")
            }
        }
    }

    @Test(arguments: AccentThemeTests.allModes) func wordsOnTheAccentRead(dark: Bool, high: Bool) {
        for (name, theme) in Self.themes {
            let f = theme.family
            #expect(ratio(f.onFill, f.fill, dark: dark, high: high) >= 4.5, "\(name) label on fill dark=\(dark) high=\(high)")
            #expect(ratio(f.subtleFg, f.subtle, dark: dark, high: high) >= 4.5, "\(name) subtle-fg on subtle dark=\(dark) high=\(high)")
            for ground in Self.grounds {
                #expect(ratio(f.subtleFg, ground, dark: dark, high: high) >= 4.5, "\(name) subtle-fg dark=\(dark) high=\(high) \(ground)")
            }
            // The check on a box that is on: the card's colour on the edge, 3:1 as a glyph.
            #expect(ratio(T.surfaceCard, f.edge, dark: dark, high: high) >= 3, "\(name) check on edge dark=\(dark) high=\(high)")
        }
    }

    /// The rule: every accent-derived colour of a product theme comes from that product's accent in every mode, Increase
    /// contrast included. No olive value equals a copper value, and each keeps the olive's hue (within 20 degrees).
    /// The label on the fill is left out: it is a neutral ink or the card colour, not an accent colour.
    @Test(arguments: AccentThemeTests.allModes) func aProductThemeDrawsNoCopper(dark: Bool, high: Bool) {
        let olive = Self.olive.family, copper = AccentTheme.copper.family
        let members: [(GlamorTokens.ColorPair, GlamorTokens.ColorPair, String)] = [
            (olive.fill, copper.fill, "fill"), (olive.hover, copper.hover, "hover"), (olive.pressed, copper.pressed, "pressed"),
            (olive.subtle, copper.subtle, "subtle"), (olive.subtleBorder, copper.subtleBorder, "subtle-border"),
            (olive.subtleFg, copper.subtleFg, "subtle-fg"), (olive.text, copper.text, "text"), (olive.edge, copper.edge, "edge"),
            (olive.focus, copper.focus, "focus"),
        ]
        let accent = AccentTheme.oklch(dark ? Self.olive.dark : Self.olive.light).2
        let copperValues = members.map { pick($0.1, dark: dark, high: high) }
        for (mine, _, name) in members {
            let value = pick(mine, dark: dark, high: high)
            #expect(!copperValues.contains(value), "\(name) dark=\(dark) high=\(high) is a copper value")
            let h = AccentTheme.oklch(value).2
            let gap = min(abs(h - accent), 360 - abs(h - accent))
            #expect(gap <= 20, "\(name) dark=\(dark) high=\(high): hue \(h) is \(gap) degrees from the olive")
        }
    }

    /// The drawn hue stays within 20 degrees of the accent (design-tokens' rule).
    @Test func theFamilyKeepsTheAccentsHue() {
        let f = Self.olive.family
        for (pair, name) in [(f.text, "text"), (f.edge, "edge"), (f.subtle, "subtle"), (f.subtleFg, "subtle-fg"), (f.focus, "focus")] {
            for dark in [false, true] {
                let accent = AccentTheme.oklch(dark ? Self.olive.dark : Self.olive.light).2
                let h = AccentTheme.oklch(pick(pair, dark: dark)).2
                let gap = min(abs(h - accent), 360 - abs(h - accent))
                #expect(gap <= 20, "\(name) dark=\(dark) \(gap)")
            }
        }
    }

    @Test func theOliveIsNotTheCopper() {
        #expect(Self.olive != .copper)
        #expect(Self.olive.family.fill.light == RGBA(0x3c / 255.0, 0x41 / 255.0, 0x10 / 255.0, 1))
        // Light on a dark fill: the card colour, since the copper's ink would not read.
        #expect(Self.olive.family.onFill.light == T.surfaceCard.light)
    }

    @Test func aBadHexGivesNoTheme() {
        #expect(AccentTheme(lightHex: "#3c41", darkHex: "#c3c88a") == nil)
        #expect(AccentTheme(lightHex: "zzzzzz", darkHex: "#c3c88a") == nil)
        // UInt32(_:radix:) alone takes a sign: six characters with a sign are not six hex digits.
        #expect(AccentTheme(lightHex: "+3c411", darkHex: "#c3c88a") == nil)
        #expect(AccentTheme(lightHex: "#3c4110", darkHex: "-00000") == nil)
        #expect(AccentTheme(lightHex: "3c4110", darkHex: "c3c88a") != nil)
    }

    @Test func theModifierSetsTheEnvironment() {
        var env = EnvironmentValues()
        env.accentTheme = Self.olive
        #expect(env.accentTheme == Self.olive)
    }
}
