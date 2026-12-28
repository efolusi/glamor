#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The verdict pill (GL143). Expected numbers come from the approved spec
/// (notes: 2026-12-29-verdict-pill-spec.md, measured on the rendered mock), not from this code.
struct VerdictPillTests {
    /// The olive sample accent the gallery uses (Zoyya's).
    static let olive = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!

    /// The pill's ground: the tone at the pill opacity over the card, as the screen composes it.
    static func ground(_ tone: Color, dark: Bool, high: Bool) -> (Double, Double, Double) {
        let a = high ? G.Opacity.increased : G.Opacity.pill
        let t = ColorMeasure.rgb(tone, dark: dark, high: high), c = ColorMeasure.rgb(G.card, dark: dark, high: high)
        return (t.0 * a + c.0 * (1 - a), t.1 * a + c.1 * (1 - a), t.2 * a + c.2 * (1 - a))
    }

    static func wordRatio(_ verdict: VerdictPill.Verdict, dark: Bool, high: Bool) -> Double {
        let tone = VerdictPill.tone(verdict)
        let x = ColorMeasure.luminance(ColorMeasure.rgb(tone, dark: dark, high: high))
        let y = ColorMeasure.luminance(ground(tone, dark: dark, high: high))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// Spec table, modes light, dark, light + IC, dark + IC.
    static let specWord: [VerdictPill.Verdict: [Double]] = [.allowed: [4.63, 5.57, 4.51, 4.99], .denied: [4.88, 4.59, 4.54, 4.52]]

    @Test(arguments: VerdictPill.Verdict.allCases) func theWordReadsOnItsGroundInEveryMode(verdict: VerdictPill.Verdict) {
        for (i, (dark, high)) in ColorMeasure.allModes.enumerated() {
            let value = Self.wordRatio(verdict, dark: dark, high: high)
            #expect(value >= 4.5, "\(verdict) dark=\(dark) high=\(high) ratio=\(value)")
            // The mock and the build agree to the second decimal; this pins the 4.51 the spec questioned.
            #expect(abs(value - Self.specWord[verdict]![i]) < 0.015, "\(verdict) dark=\(dark) high=\(high) ratio=\(value)")
        }
    }

    /// The opaque ground means the word's ratio does not depend on the row or the accent; the caption does. It holds 4.5:1
    /// on the card, a hovered row and a selected row, copper and olive, in every mode.
    @Test(arguments: [AccentTheme.copper, VerdictPillTests.olive]) func theCaptionReadsOnEveryRowGround(accent: AccentTheme) {
        for (dark, high) in ColorMeasure.allModes {
            for ground in [G.card, G.Hover.onCard, accent.subtle] {
                let value = ColorMeasure.ratio(G.text3, ground, dark: dark, high: high)
                #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
            }
        }
    }

    @Test func theCaptionOnASelectedRowMatchesTheSpec() {
        // Light and dark, normal contrast (the spec's IC rows used normal grounds, so only these two are comparable).
        let spec: [(AccentTheme, Bool, Double)] = [(.copper, false, 4.99), (.copper, true, 5.49), (Self.olive, false, 5.05), (Self.olive, true, 5.40)]
        for (accent, dark, expected) in spec {
            let value = ColorMeasure.ratio(G.text3, accent.subtle, dark: dark, high: false)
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
