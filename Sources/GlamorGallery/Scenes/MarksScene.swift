#if os(macOS)
import Glamor
import SwiftUI

/// The Pro and Soon marks, each twice: on the window and on a card, the two grounds a mark sits on inside a page.
/// A mark has no control of its own, so this scene's list in scripts/window/WindowCheck.swift has no controls: it reads
/// the marks' words, outlines and spoken names. The window is the components scene's panel ground.
/// Under them, where they move no mark: a protected item's lock, a Checkbox off and on, and a destructive button. The window
/// check does not look for those three yet; `GalleryOptionsTests` reads them from the scene's tree.
struct MarksScene: View {
    @State private var reports = false
    @State private var autoUpdate = true
    var body: some View {
        VStack(alignment: .leading, spacing: G.Space.s16) {
            rows
            VStack(alignment: .leading, spacing: G.Space.s16) { rows }
                .padding(G.Space.s16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            HStack(spacing: G.Space.s8) { Text(verbatim: "db-primary"); ProtectedMark() }
            HStack(spacing: G.Space.s16) {
                Checkbox(Words.text("toggle.title"), isOn: $reports)
                Checkbox(Words.text("switch.title"), isOn: $autoUpdate)
                Button(Words.text("action.remove"), role: .destructive) { activated("Remove") }.secondaryButton()
            }
        }
        .textStyle(.body)
        .foregroundStyle(G.text)
        .padding(G.Space.s24)
        .frame(width: 460, height: 340, alignment: .topLeading)
        .background(G.panel)
        .background(EnvironmentProbe())
    }

    /// The names are the gallery's own demo words, not a product's.
    @ViewBuilder private var rows: some View {
        HStack(spacing: G.Space.s8) { Text(Words.text("marks.sync")); Pill(mark: .pro) }
        HStack(spacing: G.Space.s8) { Text(Words.text("marks.approvals")); Pill(mark: .soon) }
    }
}
#endif
