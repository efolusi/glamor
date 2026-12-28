#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The ProtectedMark (komando's one mark of a protected target): a lock alone in the warning colour, a 12 glyph in a 16 slot so a
/// list column lines up. It is its own VoiceOver element with a name, in the person's language, or the caller's sentence.
struct ProtectedMarkTests {
    @Test func theLockIs12InA16Slot() {
        #expect(ProtectedMark.glyph == G.Icon.sm)
        #expect(ProtectedMark.slot == G.Icon.md)
        #expect(ProtectedMark.glyph == 12)
        #expect(ProtectedMark.slot == 16)
    }

    @Test func theMarkSaysProtectedInEnglishAndIndonesian() {
        #expect(GlamorText.string(.protectedMark, language: "en") == "Protected")
        #expect(GlamorText.string(.protectedMark, language: "id") == "Dilindungi")
    }

    @Test func aCallersSentenceReplacesTheDefaultName() {
        #expect(ProtectedMark(label: "Protected: every change needs your confirmation").label == "Protected: every change needs your confirmation")
        #expect(ProtectedMark().label == GlamorText.string(.protectedMark))
    }

    @MainActor @Test func theLockReadsOnACardInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            #expect(ColorMeasure.ratio(G.warn, G.card, dark: dark, high: high) >= 3, "dark=\(dark) high=\(high)")
        }
    }

    @MainActor
    @Test func voiceOverReadsTheMarkByItsName() async throws {
        let scene = HostedScene(HStack { Text(verbatim: "web-1"); ProtectedMark() }, size: CGSize(width: 200, height: 60))
        await scene.settle()
        let mark = try #require(scene.node(named: GlamorText.string(.protectedMark)), "the tree:\n\(scene.dump())")
        #expect(mark.frame.width <= ProtectedMark.slot + 0.5, "\(mark.frame)")
    }
}
#endif
