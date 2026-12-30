#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The fold chip. The look comes from the approved first-screen design of Zoyya (`.fold`: 11 semibold, text-2 on the
/// sunken ground, a capsule, the chevron then "×N"), the phrase from its copy ("8 like this, open to see each").
struct FoldChipTests {
    static func pick(_ p: GlamorTokens.ColorPair, dark: Bool, high: Bool) -> (Double, Double, Double) {
        let c = dark ? (high ? p.increasedDark : p.dark) : (high ? p.increasedLight : p.light)
        return (c.red, c.green, c.blue)
    }

    static func ratio(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let x = ColorMeasure.luminance(a), y = ColorMeasure.luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    @Test func theViewDrawsTheTokensTheTestsRead() {
        #expect(FoldChip.ink == G.text2)
        #expect(FoldChip.ground == G.subtle)
    }

    /// The count on its own opaque ground, light, dark and both with Increase contrast.
    @Test func theCountReadsOnItsGroundInEveryMode() {
        typealias C = GlamorTokens.Color
        for (dark, high) in ColorMeasure.allModes {
            let value = Self.ratio(Self.pick(C.textSecondary, dark: dark, high: high), Self.pick(C.surfaceSunken, dark: dark, high: high))
            #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
        }
    }

    @Test func sizesComeFromTheTokens() {
        #expect(FoldChip.minHeight == G.Height.pill)
        #expect(FoldChip.iconSide == 12)
        #expect(FoldChip.iconGap == G.Space.markIcon)
        #expect(FoldChip.leadingPadding == G.Space.pillIconSide)
        #expect(FoldChip.trailingPadding == 8)
    }

    @Test func oneRowIsNotAFold() {
        #expect(!FoldChip.shows(0))
        #expect(!FoldChip.shows(1))
        #expect(FoldChip.shows(2))
    }

    @Test func theCountIsGroupedForTheLanguage() {
        #expect(FoldChip.shown(8, language: "en") == "×8")
        #expect(FoldChip.shown(1000, language: "en") == "×1,000")
        #expect(FoldChip.shown(1000, language: "id") == "×1.000")
        // Grouped by the text's language, not the region: English text in Indonesia still reads "×1,000".
        #expect(FoldChip.shown(1000, language: "en-ID") == "×1,000")
        #expect(FoldChip.shown(1000, language: "id-ID") == "×1.000")
    }

    @Test func voiceOverSaysTheCountAndWhatOpeningDoes() {
        #expect(FoldChip.spoken(8, language: "en") == "8 like this, open to see each")
        #expect(FoldChip.spoken(8, language: "id") == "8 serupa, buka untuk melihat masing-masing")
        #expect(FoldChip.spoken(8, isOpen: true, language: "en") == "8 like this, shown below")
        #expect(FoldChip.spoken(8, isOpen: true, language: "id") == "8 serupa, ditampilkan di bawah")
        #expect(FoldChip.spoken(1000, language: "en") == "1,000 like this, open to see each")
    }

    @Test func theChevronShapeSaysOpenOrFolded() {
        #expect(FoldChip.symbol(isOpen: false) == "chevron.down")
        #expect(FoldChip.symbol(isOpen: true) == "chevron.up")
    }

    /// One element named by the phrase, the chevron and the count not read on their own.
    @MainActor
    @Test func voiceOverReadsOneElement() async throws {
        let name = FoldChip.spoken(8)
        let scene = HostedScene(FoldChip(count: 8), size: CGSize(width: 120, height: 40))
        await scene.settle()
        let node = try #require(scene.node(named: name), "the tree:\n\(scene.dump())")
        // Static text, not AXUnknown: VoiceOver says what kind of thing it is (release window check of v0.9.0).
        #expect(node.role == NSAccessibility.Role.staticText.rawValue, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: FoldChip.shown(8)) == nil, "the count must not be a second element:\n\(scene.dump())")
        #expect(abs(node.frame.height - FoldChip.minHeight) <= 1, "\(node.frame)")
    }

    @MainActor
    @Test func aCountOfOneDrawsNothing() async {
        let scene = HostedScene(FoldChip(count: 1), size: CGSize(width: 120, height: 40))
        await scene.settle()
        #expect(scene.node(named: FoldChip.spoken(1)) == nil, "the tree:\n\(scene.dump())")
    }
}
#endif
