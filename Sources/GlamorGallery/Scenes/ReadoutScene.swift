#if os(macOS)
import Glamor
import SwiftUI

/// The position readout of a long table: a section head with "1–N of 1,000" over a DataTable of 1,000 rows in a card.
/// The table is the one control, so this scene's list in scripts/window/WindowCheck.swift reads the readout's spoken
/// name and the scroll area's value, which must say the same rows.
struct ReadoutScene: View {
    struct Row: Identifiable {
        let id: Int
        let program: String
        let host: String
        let port: String
    }

    static let programs = ["curl", "git", "node", "ssh", "brew"]
    static let hosts = ["api.github.com", "registry.npmjs.org", "objects.githubusercontent.com", "1.1.1.1", "formulae.brew.sh"]
    static let rows = (0..<1000).map {
        Row(id: $0, program: programs[$0 % programs.count], host: hosts[($0 / 2) % hosts.count], port: $0 % 5 == 0 ? "22" : "443")
    }

    @State private var position: TablePosition?
    @State private var selection: Int? = nil
    @State private var sort: DataTableSort? = DataTableSort(column: "Host")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: G.Space.s8) {
                Text(Words.text("readout.connections")).textStyle(.body).foregroundStyle(G.text)
                Spacer()
                TableReadout(position)
            }
            .padding(.horizontal, G.Space.s12)
            .padding(.vertical, G.Space.s8)
            DataTable(columns: [DataTableColumn(title: Words.text("detail.program"), width: 100),
                                DataTableColumn(title: Words.text("readout.host")),
                                DataTableColumn(title: Words.text("detail.port"), width: 64, alignment: .trailing)],
                      items: Self.rows, selection: $selection, sort: $sort, position: $position) { r in
                Text(verbatim: r.program)
                Text(verbatim: r.host)
                Text(verbatim: r.port).monospacedDigit()
            }
        }
        .background(G.card)
        .clipShape(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous).strokeBorder(G.border))
        .padding(G.Space.s24)
        .frame(width: 460, height: 400, alignment: .top)
        .background(G.panel)
        .background(EnvironmentProbe())
    }
}
#endif
