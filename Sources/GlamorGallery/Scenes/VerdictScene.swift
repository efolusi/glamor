#if os(macOS)
import Glamor
import SwiftUI

/// The verdict pill (GL143) in the states of its approved sheet: rest, a hovered row, a selected row (the accent theme's
/// subtle ground and marker), a caption cut in a 152 cell, and a pill with no caption. A verdict has no control, so this
/// scene's list in scripts/window/WindowCheck.swift reads its spoken names and pixels only.
struct VerdictScene: View {
    @Environment(\.accentTheme) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: G.Space.s16) {
            VStack(alignment: .leading, spacing: 0) {
                row(.denied, Words.text("verdict.rule"), ground: accent.subtle, marker: true)
                row(.allowed, Words.text("verdict.noRule"), ground: G.Hover.onCard)
                row(.allowed, Words.text("verdict.builtIn"), ground: G.card)
            }
            // The rows' grounds stay inside the card's corners, as a table's do.
            .clipShape(RoundedRectangle(cornerRadius: G.radius, style: .continuous))
            .card()
            HStack(spacing: G.Space.s16) {
                VerdictPill(.allowed, caption: Words.text("verdict.serviceDown")).frame(width: 152, alignment: .leading)
                VerdictPill(.allowed)
            }
            .padding(G.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .padding(G.Space.s24)
        .frame(width: 460, height: 260, alignment: .topLeading)
        .background(G.panel)
        .background(EnvironmentProbe())
    }

    private func row(_ verdict: VerdictPill.Verdict, _ caption: String, ground: Color, marker: Bool = false) -> some View {
        VerdictPill(verdict, caption: caption)
            .padding(.horizontal, G.Space.s16)
            .frame(maxWidth: .infinity, minHeight: G.Height.row40, alignment: .leading)
            .background(ground)
            .overlay(alignment: .leading) {
                if marker { Capsule().fill(accent.selectedMarker).frame(width: G.Line.strong).padding(.vertical, G.Space.s8) }
            }
    }
}
#endif
