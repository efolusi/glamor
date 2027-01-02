#if os(macOS)
import Glamor
import SwiftUI

/// The isometric scene in its six variants, each over its name. Only the first has a label, so this scene's list in
/// scripts/window/WindowCheck.swift finds one picture and the six names, and nothing else.
struct IsometricDemoScene: View {
    static let variants: [(variant: IsometricScene.Variant, key: String)] = [
        (.allowed, "isometric.allowed"), (.denied, "isometric.denied"), (.mixed, "isometric.mixed"),
        (.empty, "isometric.empty"), (.stopped, "isometric.stopped"), (.warning, "isometric.warning"),
    ]

    var body: some View {
        VStack(spacing: G.Space.s24) {
            ForEach([0, 3], id: \.self) { first in
                HStack(spacing: G.Space.s24) {
                    ForEach(first..<first + 3, id: \.self) { cell($0) }
                }
            }
        }
        .padding(G.Space.s24)
        .frame(width: 640, height: 380)
        .background(G.panel)
        .background(EnvironmentProbe())
    }

    private func cell(_ i: Int) -> some View {
        let item = Self.variants[i]
        return VStack(spacing: G.Space.s8) {
            IsometricScene(item.variant, label: i == 0 ? Words.text("isometric.label") : nil, runsLinks: true)
            Text(Words.text(item.key)).textStyle(.caption).foregroundStyle(G.text2)
        }
        .frame(maxWidth: .infinity)
    }
}
#endif
