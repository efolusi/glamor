#if os(macOS)
import Glamor
import SwiftUI

/// The parts of a connection page: a sidebar column with a place that is not built yet (Reports, Soon), the back link
/// with its crumb, an explain box with a link, the decision chain allowed and denied, and the parent chain with a long
/// runner path and an unrecorded parent. Its controls are the three places, the back link and the explain box's link, so
/// this scene's list in scripts/window/WindowCheck.swift reads their names and the parts' spoken lines.
struct ConnectionScene: View {
    @State private var place = "connections"

    /// Data, not words: rule ids and paths read the same in every language.
    static let ruleKey = "r-1"
    static let parents: [ParentChain.Entry] = [
        .path("/home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker"),
        .path("/usr/bin/bash"),
        .notRecorded,
    ]

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            VStack(alignment: .leading, spacing: 0) {
                BackLink(Words.text("conn.connections"), current: Words.text("conn.title")) { place = "connections" }
                    .padding(.horizontal, G.Space.s24)
                    .frame(maxWidth: .infinity, minHeight: G.Height.header - G.Line.hair, alignment: .leading)
                Rectangle().fill(G.border).frame(height: G.Line.hair)
                content
            }
            .background(G.panel)
        }
        .frame(width: 760, height: 560)
        .background(G.window)
        .background(EnvironmentProbe())
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: G.Space.s2) {
            SidebarItem(Words.text("conn.connections"), symbol: "arrow.left.arrow.right", isSelected: place == "connections") { place = "connections" }
            SidebarItem(Words.text("conn.rules"), symbol: "list.bullet.clipboard", isSelected: place == "rules") { place = "rules" }
            SidebarItem(Words.text("conn.reports"), symbol: "chart.bar.doc.horizontal", isSelected: place == "reports", isSoon: true) { place = "reports" }
            Spacer(minLength: 0)
        }
        .padding(G.Space.s8)
        .frame(width: 200)
    }

    private var content: some View {
        HStack(alignment: .top, spacing: G.Space.s20) {
            VStack(alignment: .leading, spacing: G.Space.s20) {
                ExplainBox(symbol: "arrow.left.arrow.right", title: Words.text("conn.udpTitle"), text: Words.text("conn.udpWhat"),
                           link: Words.text("conn.udpSee")) {}
                section(Words.text("conn.why")) {
                    DecisionChain(verdict: .allowed, steps: [
                        DecisionStep(symbol: "list.bullet.clipboard", title: Words.text("conn.noRule"), detail: Words.text("conn.noRuleWhat"), role: .checked),
                        DecisionStep(symbol: "shield", title: Words.text("conn.modeHit"), detail: Words.text("conn.modeWhat"), role: .decided),
                    ])
                }
                section(Words.text("conn.denied")) {
                    DecisionChain(verdict: .denied, steps: [
                        DecisionStep(symbol: "nosign", title: Words.text("conn.ruleHit"), detail: Words.text("conn.ruleWhat"), key: Self.ruleKey, role: .decided),
                        DecisionStep(symbol: "shield", title: Words.text("conn.modeSkipped"), role: .skipped),
                    ])
                }
            }
            section(Words.text("conn.started")) { ParentChain(Self.parents) }
                .frame(width: 220)
        }
        .padding(G.Space.s24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: G.Space.s12) {
            Text(title).textStyle(.titleS).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(G.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
#endif
