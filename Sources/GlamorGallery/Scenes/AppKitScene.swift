#if os(macOS)
import AppKit
import Glamor
import SwiftUI

/// The four controls that are drawn by AppKit and that `ImageRenderer` cannot draw (GL100): the Deploy glass button, the
/// segmented control, the theme switch and the search field. The scene holds them still, so a picture of the window can be
/// stored as a baseline: nothing is focused (no ring, no caret), the segment and the theme are fixed, the field is empty.
/// scripts/window/WindowCheck.swift takes that picture in the `picture` mode and compares it with
/// Tests/GlamorTests/Baselines/mac-appkit-<light|dark>.png.
struct AppKitScene: View {
    @State private var segment = 1
    @State private var appearance = Appearance.light
    @State private var search = ""
    var body: some View {
        VStack(alignment: .leading, spacing: G.Space.s16) {
            HStack(spacing: G.Space.s16) {
                Button(Words.text("action.deploy")) {}.glassMainAction()
                SegmentedControl(items: ["period.day", "period.week", "period.month"].map(Words.text), selection: $segment)
                ThemeSwitch(appearance: $appearance, words: .current)
            }
            SearchBar(placeholder: Words.text("search.hosts"), text: $search)
        }
        .textStyle(.body)
        .foregroundStyle(G.text)
        .padding(G.Space.s24)
        .frame(width: 460, height: 150, alignment: .topLeading)
        .background(G.panel)
        .background(EnvironmentProbe())
        .background(ClearFirstResponder())
    }
}

/// A new window gives its first key view (the Deploy button) keyboard focus, and the picture would hold a focus ring. This
/// takes focus off once the window is up, so the picture shows the controls at rest. Nothing else in the window changes.
private struct ClearFirstResponder: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // The window's first responder is chosen after it is ordered in, so clear it on the next turns of the run loop.
            for delay in [0.1, 0.4] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.window?.makeFirstResponder(nil) }
            }
        }
    }
}
#endif
