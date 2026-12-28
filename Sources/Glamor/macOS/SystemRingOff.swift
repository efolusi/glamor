#if os(macOS)
import AppKit
import SwiftUI

extension View {
    /// Switches macOS's own focus ring off on the AppKit button SwiftUI draws for a `Menu` (glamor#194). `.focusEffectDisabled()`
    /// reaches SwiftUI's focus effect only: a `Menu` with `.menuStyle(.borderlessButton)` is an `NSPopUpButton`, which draws its
    /// own ring (a small blue mark over a Menu whose label is empty) unless its `focusRingType` is `.none`. Put it on the `Menu`.
    func systemRingOff() -> some View {
        background(SystemRingOff())
    }
}

/// A view that sits behind a `Menu`, finds the `NSPopUpButton` drawn at the same place, and sets its `focusRingType` to `.none`.
private struct SystemRingOff: NSViewRepresentable {
    func makeNSView(context: Context) -> Probe { Probe() }

    func updateNSView(_ probe: Probe, context: Context) { probe.apply() }

    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        /// A menu laid out late has no frame when the timed attempts run, so it is found as soon as this view is laid out with it.
        override func layout() {
            super.layout()
            switchOff()
        }

        /// SwiftUI builds the button after this view is updated, so the switch-off runs on the next turns of the run loop as well.
        func apply() {
            for delay in [0.0, 0.1, 0.4] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.switchOff() }
            }
        }

        private func switchOff() {
            guard let content = window?.contentView, let button = Self.popUp(under: content, matching: self),
                  button.focusRingType != .none else { return }
            button.focusRingType = .none
        }

        /// The pop-up button that overlaps this view the most, in window coordinates.
        private static func popUp(under root: NSView, matching probe: NSView) -> NSPopUpButton? {
            let mine = probe.convert(probe.bounds, to: nil)
            var best: (button: NSPopUpButton, area: CGFloat)?
            var stack = [root]
            while let view = stack.popLast() {
                stack.append(contentsOf: view.subviews)
                guard let button = view as? NSPopUpButton else { continue }
                let overlap = button.convert(button.bounds, to: nil).intersection(mine)
                let area = overlap.isNull ? 0 : overlap.width * overlap.height
                if area > 0, area > (best?.area ?? 0) { best = (button, area) }
            }
            return best?.button
        }
    }
}
#endif
