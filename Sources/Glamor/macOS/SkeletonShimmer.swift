#if os(macOS)
import SwiftUI

/// How a `Skeleton` moves. A phase from 0 to 1 says where one loop is, so the motion is a plain function of it and a test
/// reads any frame without a clock.
enum SkeletonMotion: Equatable {
    /// A band over `subtle` sweeping across the bar, left to right, linearly.
    case sweep
    /// Reduce Motion: the whole bar pulses its opacity in place. It is never still, because a still loader reads as a hung one,
    /// and nothing travels.
    case pulse
    /// Debug snapshots (`G.Motion.isOff`): one plain frame, the same every time.
    case still

    /// How low the pulse goes: half the bar's opacity, so the placeholder stays in view.
    private static let pulseLowest = 0.5

    static func resolved(reduceMotion: Bool, motionOff: Bool = G.Motion.isOff) -> SkeletonMotion {
        if motionOff { return .still }
        return reduceMotion ? .pulse : .sweep
    }

    /// How long one loop takes: one turn of the band, or the pulse down and back (design-tokens `dur.loop-slow` for both).
    var cycle: Duration { G.Motion.skeletonPeriod }

    /// Where in the loop the clock is at `date`. Every skeleton on screen reads the same clock, so they move together.
    func phase(at date: Date) -> Double {
        let parts = cycle.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        return date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: seconds) / seconds
    }

    /// The middle of the band as a fraction of the bar's width, or nil when no band moves. The band is as wide as the bar and
    /// starts and ends outside it, so a loop has no seam.
    func bandCentre(phase: Double) -> Double? {
        self == .sweep ? -0.5 + 2 * phase : nil
    }

    /// The bar's opacity: 1, except in the pulse, which goes down to `pulseLowest` and back.
    func opacity(phase: Double) -> Double {
        guard self == .pulse else { return 1 }
        return 1 - (1 - Self.pulseLowest) * (1 - cos(2 * .pi * phase)) / 2
    }
}

/// One frame of a skeleton: the `subtle` bar, and the band over it when the motion has one.
struct SkeletonFace: View {
    let motion: SkeletonMotion
    let phase: Double
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: G.Radius.r4, style: .continuous)
        shape.fill(G.subtle)
            .frame(width: width, height: height)
            .overlay(alignment: .leading) { band }
            .clipShape(shape)
            .opacity(motion.opacity(phase: phase))
    }

    /// The border colour, fading in and out across the bar's width (its mask is the fade): a lighting of `subtle`, not a second shape.
    @ViewBuilder private var band: some View {
        if let centre = motion.bandCentre(phase: phase) {
            Rectangle().fill(G.borderFill)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5), .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: width)
                .offset(x: (centre - 0.5) * width)
        }
    }
}

/// Tells whether the window that holds this view can be seen: its occlusion state, which says "not visible" while the window is
/// minimised, hidden with its app, fully covered or never shown. A skeleton pauses its loop then, so it costs nothing.
struct WindowVisibility: NSViewRepresentable {
    @Binding var isVisible: Bool

    func makeNSView(context: Context) -> Watcher { Watcher() }

    func updateNSView(_ watcher: Watcher, context: Context) {
        let binding = $isVisible
        watcher.report = { visible in if binding.wrappedValue != visible { binding.wrappedValue = visible } }
        watcher.check()
    }

    final class Watcher: NSView {
        var report: (Bool) -> Void = { _ in }
        private var observer: NSObjectProtocol?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = window.map {
                NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: $0, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.check() }
                }
            }
            check()
        }

        /// Reports on the next turn of the run loop: SwiftUI may be updating its views when AppKit calls in here.
        func check() {
            let visible = window?.occlusionState.contains(.visible) ?? false
            DispatchQueue.main.async { [weak self] in self?.report(visible) }
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}
#endif
