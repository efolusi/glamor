#if os(macOS)
import Glamor
import SwiftUI

/// The fold chip on rows of a connection list: a folded row selected (the accent theme's subtle ground and marker), a
/// hovered one, an open one with its rows below, a row at rest that is not a fold, and a large count. A fold chip has no
/// control, so this scene's list in scripts/window/WindowCheck.swift reads its spoken names and pixels only.
struct FoldScene: View {
    @Environment(\.accentTheme) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("api.github.com:443", count: 8, ground: accent.subtle, marker: true)
            row("1.1.1.1:53", count: 3, ground: G.Hover.onCard)
            row("updates.example.net:443", count: 2, isOpen: true, ground: G.card)
            row("updates.example.net:443", count: 1, ground: G.card, inner: true)
            row("updates.example.net:443", count: 1, ground: G.card, inner: true)
            row("cdn.example.com:443", count: 1, ground: G.card)
            row("telemetry.example.org:443", count: 1000, ground: G.card)
        }
        // The rows' grounds stay inside the card's corners, as a table's do.
        .clipShape(RoundedRectangle(cornerRadius: G.radius, style: .continuous))
        .card()
        .padding(G.Space.s24)
        .frame(width: 460, height: 340, alignment: .topLeading)
        .background(G.panel)
        .background(EnvironmentProbe())
    }

    private func row(_ server: String, count: Int, isOpen: Bool = false, ground: Color, marker: Bool = false,
                     inner: Bool = false) -> some View {
        HStack(spacing: G.Space.s8) {
            Text(server).textStyle(.body).foregroundStyle(inner ? G.text2 : G.text).lineLimit(1)
            FoldChip(count: count, isOpen: isOpen)
            Spacer(minLength: 0)
        }
        .padding(.leading, inner ? G.Space.s32 : G.Space.s16).padding(.trailing, G.Space.s16)
        .frame(maxWidth: .infinity, minHeight: G.Height.row40, alignment: .leading)
        .background(ground)
        .overlay(alignment: .leading) {
            if marker { Capsule().fill(accent.selectedMarker).frame(width: G.Line.strong).padding(.vertical, G.Space.s8) }
        }
    }
}
#endif
