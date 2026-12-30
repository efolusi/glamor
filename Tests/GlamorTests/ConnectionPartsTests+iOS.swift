#if os(iOS)
import SwiftUI
import Testing
@testable import Glamor

/// The connection page's parts on iOS: the touch sizes and the words, as on the Mac (`ConnectionPartsTests`).
struct ConnectionPartsTestsIOS {
    @Test func theBackLinkIsATouchTarget() {
        #expect(BackLink.minHeight == G.touch)
        #expect(BackLink.minHeight >= 44)
        #expect(BackLink.iconGap == G.Space.labelIcon)
        #expect(BackLink.ink == G.link)
        #expect(BackLink.spoken("Sambungan", language: "id") == "Kembali ke Sambungan")
    }

    @Test func theExplainBoxLinkIsATouchTarget() {
        #expect(ExplainBox.linkMinHeight == G.touch)
        #expect(ExplainBox.ground == G.subtle)
        #expect(ExplainBox.radius == G.Radius.r8)
    }

    @Test func theChainsSayTheSameWordsAsOnTheMac() {
        let step = DecisionStep(symbol: "nosign", title: "Rule 1 matched", detail: "Deny wget", key: "r-1", role: .decided)
        #expect(DecisionChain.spoken(step) == "Rule 1 matched, Deny wget r-1")
        #expect(DecisionChain.iconTone(.decided, verdict: .denied) == G.danger)
        #expect(ParentChain.spoken(.notRecorded, language: "en") == "(earlier not recorded)")
        #expect(ParentChain.railWidth == G.Line.strong)
    }

    @Test func aPlaceNotBuiltYetIsQuietAndSaysSoon() {
        let soon = SidebarItem("Reports", symbol: "doc.text", isSelected: true, isSoon: true) {}
        #expect(soon.titleInk == G.text2)
        #expect(soon.spokenValue == GlamorText.string(.markSoonSpoken))
    }
}
#endif
