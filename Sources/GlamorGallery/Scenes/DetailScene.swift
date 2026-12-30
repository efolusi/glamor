#if os(macOS)
import Glamor
import SwiftUI

/// The detail panel beside a list: a title with a quiet line under it, plain fields, a code people copy, a divider and
/// one more field. Its one control is the Copy button, so this scene's list in scripts/window/WindowCheck.swift reads
/// the heading, the fields' spoken names and that button.
struct DetailScene: View {
    /// Data, not words: a server, the name of a hash and its value read the same in every language.
    static let server = "api.github.com"
    static let hashName = "SHA-256"
    static let hash = "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity)
            DetailPanel(title: Self.server, subtitle: Words.text("detail.subtitle")) {
                DetailFields {
                    DetailField(Words.text("detail.program"), text: "git")
                    DetailField(Words.text("detail.port"), text: "443")
                    DetailField(Words.text("detail.verdict"), text: Words.text("detail.allowed"))
                }
                DetailCopyField(Self.hashName, value: Self.hash)
                DetailDivider()
                DetailFields {
                    DetailField(Words.text("detail.seen"), text: Words.text("detail.times"))
                }
            }
        }
        .frame(width: 560, height: 420)
        .background(G.panel)
        .background(EnvironmentProbe())
    }
}
#endif
