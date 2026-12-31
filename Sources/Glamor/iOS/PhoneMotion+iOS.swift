#if os(iOS)
import Foundation

/// The times behind the motion tokens as plain numbers, for code on the phone that waits or decides by them. The values are the
/// vendored ones G.Motion reads (Sources/Glamor/Motion/Motion.swift); a view animates with G.Motion, never with these.
public enum PhoneMotion {
    public typealias Token = MotionToken

    /// motion-fast: a symbol replaced, a cover fading away. Also the Reduce Motion fade.
    public static let fast: TimeInterval = GlamorTokens.Duration.durFast
    /// motion-base: something arriving or leaving in place, the conversation moving to its newest item.
    public static let base: TimeInterval = GlamorTokens.Duration.durBase
    /// delay-spinner: a spinner or skeleton waits this long, so a quick answer never flashes one.
    public static let loadingDelay: Duration = .seconds(GlamorTokens.Duration.holdSpinnerDelay)
    /// hold-spinner: once shown, the shortest time a spinner stays.
    public static let loadingHold: Duration = .seconds(GlamorTokens.Duration.holdSpinnerMin)
    /// hold-confirm: how long "Copied" stays.
    public static let confirmHold: Duration = .seconds(GlamorTokens.Duration.holdConfirm)

    /// How long a token runs. With Reduce Motion a move becomes the motion-fast fade, and a progress bar jumps.
    public static func seconds(_ token: Token, reduceMotion: Bool) -> TimeInterval {
        switch token {
        case .fast: fast
        case .base: reduceMotion ? fast : base
        case .slow: reduceMotion ? fast : GlamorTokens.Duration.durSlow
        case .modal: reduceMotion ? fast : GlamorTokens.Duration.durModal
        case .progress: reduceMotion ? 0 : GlamorTokens.Duration.durProgress
        }
    }

    /// Whether anything may move (slide, scroll). With Reduce Motion nothing travels.
    public static func travels(_ token: Token, reduceMotion: Bool) -> Bool { token != .fast && !reduceMotion }

    /// How much longer a spinner shown for `shownFor` must stay once the work is done.
    public static func holdLeft(shownFor: Duration) -> Duration { max(.zero, loadingHold - shownFor) }
}
#endif
