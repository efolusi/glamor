#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// Pictures of the DataTable position readout for a person to look at (no baseline): a connection list of 1,000 rows in a card
/// under its section head, drawn in a real window and scrolled to row 512, in light, dark and both with Increase contrast.
/// Runs only with GLAMOR_REVIEW_SHOTS set to a folder.
@MainActor
struct ReadoutShotsTests {
    struct Connection: Identifiable {
        let id: Int
        let program: String
        let host: String
        let port: String
        let allowed: Bool
    }

    static let programs = ["curl", "git", "Safari", "node", "ssh", "brew"]
    static let hosts = ["api.github.com", "registry.npmjs.org", "objects.githubusercontent.com", "ghcr.io", "1.1.1.1", "formulae.brew.sh"]
    static let connections = (0..<1000).map {
        Connection(id: $0, program: programs[$0 % programs.count], host: hosts[($0 / 2) % hosts.count],
                   port: $0 % 5 == 0 ? "22" : "443", allowed: $0 % 7 != 3)
    }

    struct Scene: View {
        @State var position: TablePosition?
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: G.Space.s8) {
                    Text(verbatim: "Connections").textStyle(.body).foregroundStyle(G.text)
                    Spacer()
                    TableReadout(position)
                }
                .padding(.horizontal, G.Space.s12)
                .padding(.vertical, G.Space.s8)
                DataTable(columns: [DataTableColumn(title: "Program", width: 120), DataTableColumn(title: "Host"),
                                    DataTableColumn(title: "Port", width: 72, alignment: .trailing),
                                    DataTableColumn(title: "Verdict", width: 120)],
                          items: ReadoutShotsTests.connections, selection: .constant(515), sort: .constant(DataTableSort(column: "Host")),
                          position: $position) { c in
                    Text(verbatim: c.program)
                    Text(verbatim: c.host)
                    Text(verbatim: c.port).monospacedDigit()
                    VerdictPill(c.allowed ? .allowed : .denied)
                }
                .frame(height: DataTableMetric.header + G.Line.hair + 416)
            }
            .background(G.card)
            .clipShape(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous).strokeBorder(G.border))
            .padding(G.Space.s24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(G.panel)
        }
    }

    @Test(.enabled(if: ReviewShotsTests.folder != nil), arguments: ReviewShotsTests.modes)
    func readout(mode: ReviewShotsTests.Mode) async throws {
        let folder = try #require(ReviewShotsTests.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let scene = HostedScene(Scene(), size: CGSize(width: 720, height: 560))
        scene.window.appearance = NSAppearance(named: mode.appearance)
        await scene.settle()
        let scroll = try #require(scene.scrollViews().first)
        scroll.contentView.scroll(to: CGPoint(x: 0, y: 511 * 32))
        scroll.reflectScrolledClipView(scroll.contentView)
        await scene.settle()
        let bitmap = try #require(scene.host.bitmapImageRepForCachingDisplay(in: scene.host.bounds))
        scene.host.cacheDisplay(in: scene.host.bounds, to: bitmap)
        let png = try #require(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: folder.appendingPathComponent("mac-readout-\(mode.name).png"))
    }
}
#endif
