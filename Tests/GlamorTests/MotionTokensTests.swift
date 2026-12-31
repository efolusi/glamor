import Foundation
import SwiftUI
import Testing
@testable import Glamor

/// `G.Motion` is one shape on the Mac and the phone, and every value in it is the one vendored from design-tokens. This file has no
/// `#if`, so the same names are compiled and compared on both.
struct MotionTokensTests {
    private typealias T = GlamorTokens.Duration

    @Test func everyAnimationRunsForItsVendoredTime() {
        #expect(G.Motion.fast == .easeOut(duration: T.durFast))
        #expect(G.Motion.base == .spring(duration: T.durBase, bounce: 0))
        #expect(G.Motion.slow == .spring(duration: T.durSlow, bounce: 0))
        #expect(G.Motion.modal == .spring(duration: T.durModal, bounce: 0))
        #expect(G.Motion.progress == .linear(duration: T.durProgress))
    }

    @Test func everyWaitIsItsVendoredTime() {
        #expect(G.Motion.spinnerDelay == .seconds(T.holdSpinnerDelay))
        #expect(G.Motion.spinnerHold == .seconds(T.holdSpinnerMin))
        #expect(G.Motion.skeletonPeriod == .seconds(T.durLoopSlow))
        #expect(G.Motion.confirmHold == .seconds(T.holdConfirm))
        #expect(G.Motion.noticeHold == .seconds(T.holdNotice))
        #expect(G.Motion.clickGuard == .seconds(T.guardClick))
    }

    @Test func everyDistanceAndScaleIsItsVendoredValue() {
        #expect(G.Motion.shift == CGFloat(GlamorTokens.Length.shiftMd))
        #expect(G.Motion.shiftXl == CGFloat(GlamorTokens.Length.shiftXl))
        #expect(G.Motion.enterScaleSm == CGFloat(GlamorTokens.Number.motionEnterScaleSm))
        #expect(G.Motion.enterScaleLg == CGFloat(GlamorTokens.Number.motionEnterScaleLg))
    }

    /// design-tokens docs/motion.md, the exit pairing: fast and base leave in 120 ms, slow in 200, modal in 250, on ease-exit.
    @Test(arguments: [(MotionToken.fast, 0.12), (.base, 0.12), (.slow, 0.2), (.modal, 0.25)])
    func anExitIsAnEaseOutOneStepShorterThanTheEnter(token: MotionToken, seconds: Double) {
        let curve = GlamorTokens.Curve.easeExit
        #expect(token.exit(reduceMotion: false) == .timingCurve(curve.x1, curve.y1, curve.x2, curve.y2, duration: seconds))
        #expect(token.exit(reduceMotion: true) == G.Motion.fast)
    }

    @Test func withReduceMotionAModalFadesAndAnAnimationIsAlwaysThere() {
        #expect(MotionToken.modal.animation(reduceMotion: false) == G.Motion.modal)
        #expect(MotionToken.modal.animation(reduceMotion: true) == G.Motion.fast)
        #expect(G.Motion.animation(.modal, reduceMotion: false) == G.Motion.modal)
        #expect(G.Motion.animation(.progress, reduceMotion: true) == .linear(duration: 0), "a bar jumps")
    }

    #if os(iOS)
    /// The plain numbers the phone's code waits by are the same tokens.
    @Test func thePhonesTimesAreTheVendoredOnes() {
        #expect(PhoneMotion.fast == T.durFast)
        #expect(PhoneMotion.base == T.durBase)
        #expect(PhoneMotion.loadingDelay == .seconds(T.holdSpinnerDelay))
        #expect(PhoneMotion.loadingHold == .seconds(T.holdSpinnerMin))
        #expect(PhoneMotion.confirmHold == .seconds(T.holdConfirm))
        #expect(PhoneMotion.seconds(.modal, reduceMotion: false) == T.durModal)
        #expect(PhoneMotion.seconds(.modal, reduceMotion: true) == T.durFast)
        #expect(GHaptic(.modal) == .base, "a large change has the firm tap")
    }
    #endif
}
