#if os(macOS)
import Glamor
import Testing

/// The Mac scales are written as numbers in `G`; guidelines/ecosystem.md says each is a shared design-tokens value.
struct PlatformScaleTests {
    typealias Shared = GlamorTokens.Length

    @Test func theMacSpacingIsSharedValues() {
        #expect([G.Space.s2, G.Space.s4, G.Space.s8, G.Space.s12, G.Space.s16, G.Space.s20, G.Space.s24, G.Space.s32, G.Space.s40, G.Space.s48].map { Double($0) }
            == [Shared.space05, Shared.space1, Shared.space2, Shared.space3, Shared.space4, Shared.space5, Shared.space6, Shared.space8, Shared.space10, Shared.space12])
    }

    @Test func theMacRadiiAreSharedValues() {
        #expect([G.Radius.r4, G.Radius.r6, G.Radius.r8, G.Radius.r12, G.Radius.r16].map { Double($0) }
            == [Shared.radiusXs, Shared.radiusXsPlus, Shared.radiusSmMinus, Shared.radiusMdMinus, Shared.radiusMd])
    }

    @Test func theMacControlHeightsAreSharedValues() {
        #expect([G.Height.control24, G.Height.control28, G.Height.control32, G.Height.control40].map { Double($0) }
            == [Shared.controlHXs, Shared.controlHSm, Shared.controlHSmPlus, Shared.controlHMdPlus])
    }
}
#endif
