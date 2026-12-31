import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// Motion only explains a change: what changed, where it went, or that it is still working
// (guidelines/overview.md › Motion, components/MotionSpec). Views never write a curve or a duration:
// they use these tokens, and scripts/check-motion.sh fails on a literal one anywhere else.
// The Mac and the phone read this one file, and every time comes from the vendored GlamorTokens.
//
// Springs (bounce 0) are for what moves or resizes. A change of colour or opacity alone takes `fast`, an ease-out.

public extension G {
    enum Motion {
        /// motion-fast: a symbol replaced, the copied check, the drop ring. Also the Reduce Motion fade.
        public static let fast: Animation = .easeOut(duration: GlamorTokens.Duration.durFast)
        /// motion-base: something arriving or leaving in place (a notice, a banner, an approval card).
        public static let base: Animation = .spring(duration: GlamorTokens.Duration.durBase, bounce: 0)
        /// motion-slow: a panel (the agent drawer, the transfer queue folding).
        public static let slow: Animation = .spring(duration: GlamorTokens.Duration.durSlow, bounce: 0)
        /// motion-modal: a modal or a full-size panel arriving (400 ms). The one long move; it leaves in motion-slow's time (`MotionToken.exit`).
        public static let modal: Animation = .spring(duration: GlamorTokens.Duration.durModal, bounce: 0)
        /// motion-progress: a bar moving to its new value, so it never jumps.
        public static let progress: Animation = .linear(duration: GlamorTokens.Duration.durProgress)
        /// motion-shift: how far an arriving thing travels (G.Space.s8).
        public static let shift: CGFloat = G.Space.s8
        /// motion-shift-xl: a long travel, a page or a side panel arriving (32). With Reduce Motion use 0.
        public static let shiftXl: CGFloat = CGFloat(GlamorTokens.Length.shiftXl)
        /// motion-enter-scale-sm: the scale a tooltip or a dropdown arrives from. With Reduce Motion use 1.
        public static let enterScaleSm: CGFloat = CGFloat(GlamorTokens.Number.motionEnterScaleSm)
        /// motion-enter-scale-lg: the scale a modal or a panel arrives from; a larger surface scales less. With Reduce Motion use 1.
        public static let enterScaleLg: CGFloat = CGFloat(GlamorTokens.Number.motionEnterScaleLg)

        /// delay-spinner: a spinner or skeleton waits this long, so fast work never flashes one.
        public static let spinnerDelay: Duration = .seconds(GlamorTokens.Duration.holdSpinnerDelay)
        /// hold-spinner: once shown, the shortest time it stays.
        public static let spinnerHold: Duration = .seconds(GlamorTokens.Duration.holdSpinnerMin)
        /// dur-loop-slow: one turn of the skeleton's band, and the whole of its Reduce Motion pulse, down and back (1.6 s).
        public static let skeletonPeriod: Duration = .seconds(GlamorTokens.Duration.durLoopSlow)
        /// The clock of a loop that says "still working" (the skeleton): a new date every display frame, none while `paused`.
        /// The loop's view pauses it when nobody can see it, and the clock stops when the view leaves.
        static func loopClock(paused: Bool) -> AnimationTimelineSchedule { .animation(minimumInterval: nil, paused: paused) }
        /// hold-confirm: how long the copied check stays.
        public static let confirmHold: Duration = .seconds(GlamorTokens.Duration.holdConfirm)
        /// hold-notice: how long a success notice stays.
        public static let noticeHold: Duration = .seconds(GlamorTokens.Duration.holdNotice)
        /// guard-click: a card that arrives on its own ignores clicks this long. Never the keyboard.
        public static let clickGuard: Duration = .seconds(GlamorTokens.Duration.guardClick)

        /// Debug snapshots draw every G.Motion animation off, so renders are the same every time.
        public static let isOff = ProcessInfo.processInfo.environment["KOMANDO_APP_SNAPSHOT"] != nil

        /// Reduce Motion from the system, for code that has no view environment (withGAnimation).
        @MainActor public static var systemReducesMotion: Bool {
            #if os(macOS)
            return NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            #else
            return UIAccessibility.isReduceMotionEnabled
            #endif
        }

        /// The `Animation` for a token, for code that needs one. Where the token has none (a bar with Reduce Motion, a debug
        /// snapshot) it takes no time, so the change is a jump.
        public static func animation(_ token: MotionToken, reduceMotion: Bool) -> Animation {
            token.animation(reduceMotion: reduceMotion) ?? .linear(duration: 0)
        }
    }
}

/// The kinds of motion. Each knows its Reduce Motion fallback, so a view never reads the setting.
public enum MotionToken: Sendable {
    case fast, base, slow, modal, progress

    /// The animation to run, or nil for none. With Reduce Motion, base, slow and modal become the motion-fast
    /// fade (their transitions drop the travel, see `gTransition`), and a progress bar jumps.
    public func animation(reduceMotion: Bool) -> Animation? {
        if G.Motion.isOff { return nil }
        switch self {
        case .fast: return G.Motion.fast
        case .base: return reduceMotion ? G.Motion.fast : G.Motion.base
        case .slow: return reduceMotion ? G.Motion.fast : G.Motion.slow
        case .modal: return reduceMotion ? G.Motion.fast : G.Motion.modal
        case .progress: return reduceMotion ? nil : G.Motion.progress
        }
    }

    /// The animation for something that leaves: ease-exit, one step shorter than it arrived (base in motion-fast's time, slow in
    /// motion-base's, modal in motion-slow's), as design-tokens pairs them. With Reduce Motion it is the motion-fast fade.
    public func exit(reduceMotion: Bool) -> Animation? {
        if G.Motion.isOff { return nil }
        if reduceMotion { return G.Motion.fast }
        let curve = GlamorTokens.Curve.easeExit
        return .timingCurve(curve.x1, curve.y1, curve.x2, curve.y2, duration: exitSeconds)
    }

    var exitSeconds: Double {
        switch self {
        case .fast, .base, .progress: GlamorTokens.Duration.durFast
        case .slow: GlamorTokens.Duration.durBase
        case .modal: GlamorTokens.Duration.durSlow
        }
    }
}

/// How something arrives and leaves.
public enum MotionTransition: Sendable {
    /// Fades in moving motion-shift (8) from above (a notice) or below (a card).
    case appear(from: VerticalEdge)
    /// Fades only: the lock cover, a drop ring, a label.
    case fade
    /// Slides in from the trailing edge: the agent drawer.
    case drawer

    /// With Reduce Motion nothing travels: every transition is a fade.
    public func transition(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        switch self {
        case .appear(let edge): return .opacity.combined(with: .offset(y: edge == .top ? -G.Motion.shift : G.Motion.shift))
        case .fade: return .opacity
        case .drawer: return .move(edge: .trailing).combined(with: .opacity)
        }
    }
}

private struct KAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let token: MotionToken
    let value: V
    func body(content: Content) -> some View {
        content.animation(token.animation(reduceMotion: reduceMotion), value: value)
    }
}

private struct KTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let kind: MotionTransition
    func body(content: Content) -> some View {
        content.transition(kind.transition(reduceMotion: reduceMotion))
    }
}

/// guard-click: for a card that arrives on its own (the agent's approval card). Clicks and taps wait
/// 300 ms after it appears, so a click meant for the old layout can't press Allow Once. Nothing is
/// dimmed, and the keyboard (Return, Esc, Tab) is never blocked.
private struct ClickGuard: ViewModifier {
    @State private var ready = false
    func body(content: Content) -> some View {
        content
            .allowsHitTesting(ready)
            .task {
                if !G.Motion.isOff { try? await Task.sleep(for: G.Motion.clickGuard) }
                ready = true
            }
    }
}

public extension View {
    /// Animates changes of `value` with a motion token, following Reduce Motion.
    func gAnimation<V: Equatable>(_ token: MotionToken, value: V) -> some View {
        modifier(KAnimation(token: token, value: value))
    }

    /// How this view arrives and leaves, following Reduce Motion. Pair it with gAnimation or withGAnimation.
    func gTransition(_ kind: MotionTransition) -> some View {
        modifier(KTransition(kind: kind))
    }

    /// guard-click: ignores clicks and taps for the first 300 ms after the view appears.
    func clickGuard() -> some View { modifier(ClickGuard()) }
}

/// withAnimation with a motion token, following the system's Reduce Motion.
@MainActor @discardableResult
func withGAnimation<Result>(_ token: MotionToken, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(token.animation(reduceMotion: G.Motion.systemReducesMotion), body)
}
