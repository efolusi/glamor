#if os(iOS)
import Glamor
import SwiftUI
import Testing
import UIKit

/// The iOS gallery scene: icon tiles, status dots, pills and severity marks, in light and dark, at a phone and a tablet
/// width (GL83), each checked against its baseline in Tests/GlamorTests/Baselines (see SnapshotBaseline and
/// Baselines/README.md). It runs only when one of the snapshot switches is set; on a simulator pass them with
/// SIMCTL_CHILD_ in front, which scripts/check-snapshots.sh --ios does.
@MainActor
struct SnapshotTestsIOS {
    /// A phone (390, the width of an iPhone 12 to 16) and an iPad (820, the width of an iPad Air 11-inch in portrait).
    static let widths: [(name: String, points: CGFloat)] = [("phone", 390), ("tablet", 820)]

    private func gallery(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: G.Space.s12) {
            HStack(spacing: G.Space.s12) {
                IconTile(symbol: "server.rack")
                IconTile(symbol: "cylinder.split.1x2", tint: G.ok)
                IconTile(symbol: "plus")
            }
            HStack(spacing: G.Space.s8) {
                StatusDot(color: G.ok); Pill(text: "Running", color: G.ok)
                StatusDot(color: G.warn); Pill(text: "Degraded", color: G.warn)
                StatusDot(color: G.danger); Pill(text: "Stopped", color: G.danger)
            }
            HStack(spacing: G.Space.s8) { Pill(mark: .pro); Pill(mark: .soon) }
            HStack(spacing: G.Space.s8) {
                SeverityMark(problem: true); Text("A problem").foregroundStyle(G.text)
                SeverityMark(problem: false); Text("A warning").foregroundStyle(G.text2)
            }
        }
        .padding(G.Space.s12)
        .frame(width: width, alignment: .leading)
        .background(G.card)
    }

    @Test(.enabled(if: SnapshotBaseline.wanted), arguments: [false, true], SnapshotTestsIOS.widths.map(\.name))
    func gallery(dark: Bool, width: String) throws {
        let points = try #require(Self.widths.first { $0.name == width }).points
        let renderer = ImageRenderer(content: gallery(width: points).environment(\.colorScheme, dark ? .dark : .light))
        // Two pixels to a point: a baseline is about 100 KB at most (Baselines/README.md).
        renderer.scale = 2
        let traits = UITraitCollection { $0.userInterfaceStyle = dark ? .dark : .light }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try SnapshotBaseline.check(try #require(png), named: "ios-gallery-\(dark ? "dark" : "light")-\(width)")
    }
}
#endif
