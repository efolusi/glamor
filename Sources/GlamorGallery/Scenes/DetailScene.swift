#if os(macOS)
import Glamor
import SwiftUI

/// The detail panel beside a list: a title with a quiet line under it, plain fields, a code people copy, a divider and
/// one more field. Its one control is the Copy button, so this scene's list in scripts/window/WindowCheck.swift reads
/// the heading, the fields' spoken names and that button.
struct DetailScene: View {
    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity)
            DetailPanel(title: "api.github.com", subtitle: "Today, 10:42") {
                DetailFields {
                    DetailField("Program", text: "git")
                    DetailField("Port", text: "443")
                    DetailField("Verdict", text: "Allowed")
                }
                DetailCopyField("SHA-256", value: "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08")
                DetailDivider()
                DetailFields {
                    DetailField("Seen", text: "8 times")
                }
            }
        }
        .frame(width: 560, height: 420)
        .background(G.panel)
        .background(EnvironmentProbe())
    }
}
#endif
