#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The verdict pill. Expected numbers come from the approved spec
/// (measured on the rendered mock of the approved design), not from this code.
struct VerdictPillTests {
    /// The olive sample accent the gallery uses (Zoyya's).
    static let olive = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!

    /// A token pair as the screen shows it in one mode. Read from the pair itself: `ColorMeasure` under a high-contrast
    /// appearance resolved the normal pair (measured: success600 came back as its normal light value), so it cannot show
    /// Increase contrast.
    static func pick(_ p: GlamorTokens.ColorPair, dark: Bool, high: Bool) -> (Double, Double, Double) {
        let c = dark ? (high ? p.increasedDark : p.dark) : (high ? p.increasedLight : p.light)
        return (c.red, c.green, c.blue)
    }

    static func ratio(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let x = ColorMeasure.luminance(a), y = ColorMeasure.luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    static func tonePair(_ verdict: VerdictPill.Verdict) -> GlamorTokens.ColorPair {
        verdict == .allowed ? GlamorTokens.Color.success600 : GlamorTokens.Color.danger600
    }

    /// The word on its ground: the tone at the pill opacity (16% with Increase contrast) over the card.
    static func wordRatio(_ verdict: VerdictPill.Verdict, dark: Bool, high: Bool) -> Double {
        let a = high ? G.Opacity.increased : G.Opacity.pill
        let t = pick(tonePair(verdict), dark: dark, high: high), c = pick(GlamorTokens.Color.surfaceCard, dark: dark, high: high)
        return ratio(t, (t.0 * a + c.0 * (1 - a), t.1 * a + c.1 * (1 - a), t.2 * a + c.2 * (1 - a)))
    }

    @Test func theViewDrawsTheTokensTheTestsRead() {
        #expect(VerdictPill.tone(.allowed) == G.ok)
        #expect(VerdictPill.tone(.denied) == G.danger)
    }

    /// Spec table, modes light, dark, light + IC, dark + IC.
    /// Allowed light and light + IC follow design-tokens v0.20.0, whose light success600 is darker (#1E6E32, IC #1A6B2F):
    /// measured by hand with the WCAG formula on those hex values at 10% and 16% over white (the old #2F7A40 and #2D753D
    /// give the spec's 4.62 and 4.51 back the same way). Denied and both dark values are the spec's.
    static let specWord: [VerdictPill.Verdict: [Double]] = [.allowed: [5.45, 5.57, 5.18, 4.99], .denied: [4.88, 4.59, 4.54, 4.52]]

    @Test(arguments: VerdictPill.Verdict.allCases) func theWordReadsOnItsGroundInEveryMode(verdict: VerdictPill.Verdict) {
        for (i, (dark, high)) in ColorMeasure.allModes.enumerated() {
            let value = Self.wordRatio(verdict, dark: dark, high: high)
            #expect(value >= 4.5, "\(verdict) dark=\(dark) high=\(high) ratio=\(value)")
            // Pinned to the spec's numbers; 0.03 covers the mock's rounding of colours to hex (largest gap seen: 0.021).
            #expect(abs(value - Self.specWord[verdict]![i]) < 0.03, "\(verdict) dark=\(dark) high=\(high) ratio=\(value)")
        }
    }

    /// The opaque ground means the word's ratio does not depend on the row or the accent; the caption does. It holds 4.5:1
    /// on the card, a hovered row and a selected row, copper and olive, in every mode.
    @Test(arguments: [AccentTheme.copper, VerdictPillTests.olive]) func theCaptionReadsOnEveryRowGround(accent: AccentTheme) {
        typealias C = GlamorTokens.Color
        for (dark, high) in ColorMeasure.allModes {
            for ground in [C.surfaceCard, C.stateHoverOnCard, accent.family.subtle] {
                let value = Self.ratio(Self.pick(C.textMuted, dark: dark, high: high), Self.pick(ground, dark: dark, high: high))
                #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
            }
        }
    }

    @Test func theCaptionOnASelectedRowMatchesTheSpec() {
        // Light and dark, normal contrast (the spec's IC rows used normal grounds, so only these two are comparable).
        let spec: [(AccentTheme, Bool, Double)] = [(.copper, false, 4.99), (.copper, true, 5.49), (Self.olive, false, 5.05), (Self.olive, true, 5.40)]
        for (accent, dark, expected) in spec {
            let value = Self.ratio(Self.pick(GlamorTokens.Color.textMuted, dark: dark, high: false), Self.pick(accent.family.subtle, dark: dark, high: false))
            #expect(abs(value - expected) < 0.03, "dark=\(dark) ratio=\(value) spec=\(expected)")
        }
    }

    @Test func sizesComeFromTheSpec() {
        #expect(VerdictPill.minHeight == 20)
        #expect(VerdictPill.iconSide == 12)
        #expect(VerdictPill.iconGap == 4)
        #expect(VerdictPill.leadingPadding == 6)
        #expect(VerdictPill.trailingPadding == 8)
        #expect(VerdictPill.captionGap == 8)
    }

    @Test func theWordsAreInEnglishAndIndonesian() {
        #expect(VerdictPill.word(.allowed, language: "en") == "Allowed")
        #expect(VerdictPill.word(.denied, language: "en") == "Denied")
        #expect(VerdictPill.word(.allowed, language: "id") == "Diizinkan")
        #expect(VerdictPill.word(.denied, language: "id") == "Ditolak")
    }

    @Test func voiceOverSaysTheWordThenTheCaption() {
        #expect(VerdictPill.spoken(.denied, caption: "rule 1", language: "en") == "Denied, rule 1")
        #expect(VerdictPill.spoken(.denied, caption: "aturan 1", language: "id") == "Ditolak, aturan 1")
        #expect(VerdictPill.spoken(.allowed, caption: nil, language: "en") == "Allowed")
        #expect(VerdictPill.spoken(.allowed, caption: "", language: "en") == "Allowed")
    }

    @Test func theShapeDiffersNotOnlyTheColour() {
        #expect(VerdictPill.symbol(.allowed) != VerdictPill.symbol(.denied))
    }

    /// One element named by the phrase, the icon not read, and nothing focusable.
    @MainActor
    @Test func voiceOverReadsOneElementAndTheIconIsHidden() async throws {
        let name = VerdictPill.spoken(.denied, caption: "rule 1")
        let scene = HostedScene(VerdictPill(.denied, caption: "rule 1"), size: CGSize(width: 240, height: 40))
        await scene.settle()
        let node = try #require(scene.node(named: name), "the tree:\n\(scene.dump())")
        #expect(scene.node(named: VerdictPill.word(.denied)) == nil, "the word must not be a second stop:\n\(scene.dump())")
        #expect(abs(node.frame.height - VerdictPill.minHeight) <= 1, "\(node.frame)")
    }
}
#endif
