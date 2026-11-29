#if os(macOS)
import AppKit
import SwiftUI

extension View {
    /// Draws this text field's placeholder in `color` (GL103). SwiftUI's macOS `TextField` takes only the words of its
    /// `prompt`: a colour set on the prompt `Text` is dropped, and the field's cell draws the system placeholder colour
    /// (1.65:1 in light and 1.18:1 in dark on the glass field, read from the real window). This sets the colour on the
    /// cell itself. Put it on the `TextField`.
    func placeholderInk(_ color: Color) -> some View {
        background(PlaceholderInk(color: color))
    }
}

/// A view that sits behind a `TextField`, finds the `NSTextField` drawn at the same place, and gives its placeholder
/// the colour. The colour is dynamic (light, dark, Increase contrast), so the cell resolves it when it draws.
private struct PlaceholderInk: NSViewRepresentable {
    let color: Color

    func makeNSView(context: Context) -> Probe { Probe() }

    func updateNSView(_ probe: Probe, context: Context) {
        probe.ink = NSColor(color)
        probe.apply()
    }

    final class Probe: NSView {
        var ink: NSColor = .placeholderTextColor

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        /// A field that is laid out late (a lazy row, a sheet that animates in, a heavy first frame) has no frame when the timed
        /// attempts below run, so it is found as soon as this view is laid out with it (GL104).
        override func layout() {
            super.layout()
            paint()
        }

        /// The window changed appearance (the theme switch, Increase contrast).
        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            paint()
        }

        /// SwiftUI builds the field and sets its prompt after this view is updated, so the colour is applied on the next
        /// turns of the run loop as well, and again whenever SwiftUI updates this view (a new prompt, a new language).
        func apply() {
            for delay in [0.0, 0.1, 0.4] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.paint() }
            }
        }

        /// The field this view colours, and the two observers that tell it when SwiftUI sets the placeholder again (GL104): SwiftUI
        /// sets the field's placeholder string whenever its text changes, which gives the cell back its system colour.
        private weak var observed: NSTextField?
        private var observers: [NSKeyValueObservation] = []

        private func watch(_ field: NSTextField) {
            guard observed !== field else { return }
            observed = field
            observers = [
                field.observe(\.placeholderString) { [weak self] _, _ in DispatchQueue.main.async { self?.paint() } },
                field.observe(\.placeholderAttributedString) { [weak self] _, _ in DispatchQueue.main.async { self?.paint() } },
            ]
        }

        private func paint() {
            guard let content = window?.contentView, let field = Self.field(under: content, matching: self) else { return }
            watch(field)
            if let drawn = field.placeholderAttributedString, drawn.length > 0,
               let current = drawn.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor, current == ink { return }
            let placeholder = NSMutableAttributedString(attributedString: field.placeholderAttributedString
                ?? NSAttributedString(string: field.placeholderString ?? "", attributes: [.font: field.font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)]))
            guard placeholder.length > 0 else { return }
            placeholder.addAttribute(.foregroundColor, value: ink, range: NSRange(location: 0, length: placeholder.length))
            field.placeholderAttributedString = placeholder
        }

        /// The text field that covers this view: the one whose frame, in window coordinates, overlaps it the most.
        private static func field(under root: NSView, matching probe: NSView) -> NSTextField? {
            let mine = probe.convert(probe.bounds, to: nil)
            var best: (field: NSTextField, area: CGFloat)?
            var stack = [root]
            while let view = stack.popLast() {
                stack.append(contentsOf: view.subviews)
                guard let field = view as? NSTextField, field.placeholderAttributedString != nil || field.placeholderString != nil else { continue }
                let overlap = field.convert(field.bounds, to: nil).intersection(mine)
                let area = overlap.isNull ? 0 : overlap.width * overlap.height
                if area > 0, area > (best?.area ?? 0) { best = (field, area) }
            }
            return best?.field
        }
    }
}
#endif
