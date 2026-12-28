#if os(macOS)
import AppKit
import SwiftUI

extension View {
    /// Switches macOS's own focus ring off on the AppKit control SwiftUI draws for a `Menu` or a `.switch` `Toggle` (glamor#194).
    /// `.focusEffectDisabled()` reaches SwiftUI's focus effect only: a `Menu` with `.menuStyle(.borderlessButton)` is an
    /// `NSPopUpButton` and a `.switch` Toggle a `PlatformSwitch`, AppKit controls that take first responder and draw their own
    /// ring unless their `focusRingType` is `.none`. Put it on the `Menu` or the `Toggle`, and draw Glamor's ring from `@FocusState`.
    func systemRingOff() -> some View {
        background(SystemRingOff())
    }
}

/// A view that sits behind a `Menu` or a `Toggle`, finds the AppKit control drawn at the same place, and sets its `focusRingType` to `.none`.
private struct SystemRingOff: NSViewRepresentable {
    func makeNSView(context: Context) -> Probe { Probe() }

    func updateNSView(_ probe: Probe, context: Context) { probe.apply() }

    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        /// A control laid out late has no frame when the timed attempts run, so it is found as soon as this view is laid out with it.
        override func layout() {
            super.layout()
            switchOff()
        }

        /// SwiftUI builds the control after this view is updated, so the switch-off runs on the next turns of the run loop as well.
        func apply() {
            for delay in [0.0, 0.1, 0.4] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.switchOff() }
            }
        }

        /// The control found once, kept weakly: layout runs on every hover, so the window's tree is walked only until it is found,
        /// and again only when that control left the window.
        private weak var found: NSView?

        private func switchOff() {
            guard let window else { return }
            if found?.window !== window { found = window.contentView.flatMap { systemRingTarget(under: $0, matching: self) } }
            guard let control = found, control.focusRingType != .none else { return }
            control.focusRingType = .none
        }
    }
}

/// The AppKit view that takes first responder and overlaps `probe` the most, in window coordinates. On a tie the smaller view
/// wins, and on the same size the deeper one (the walk reaches a child after its parent): a child over its focusable
/// container, so the container never loses its ring in the child's place.
func systemRingTarget(under root: NSView, matching probe: NSView) -> NSView? {
    let mine = probe.convert(probe.bounds, to: nil)
    var best: (control: NSView, area: CGFloat, size: CGFloat)?
    var stack = [root]
    while let view = stack.popLast() {
        stack.append(contentsOf: view.subviews)
        guard view !== probe, view.acceptsFirstResponder else { continue }
        let frame = view.convert(view.bounds, to: nil)
        let overlap = frame.intersection(mine)
        let area = overlap.isNull ? 0 : overlap.width * overlap.height
        let size = frame.width * frame.height
        guard area > 0 else { continue }
        if let b = best, area < b.area || (area == b.area && size > b.size) { continue }
        best = (view, area, size)
    }
    return best?.control
}
#endif
