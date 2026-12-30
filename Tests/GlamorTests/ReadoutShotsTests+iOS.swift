#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// Pictures of the position readout and thumb on iPhone for a person to look at (no baseline): a phone connection list of 1,000
/// rows of 44 at rows 512 to 524, its head with `TableReadout` and its `ScrollThumb` placed as `tablePosition` places them, in
/// light, dark and both with Increase Contrast. ImageRenderer draws no scroll view, so the rows in view are laid out in place.
/// Runs only with GLAMOR_REVIEW_SHOTS set (on a simulator through TEST_RUNNER_GLAMOR_REVIEW_SHOTS).
@MainActor
struct ReadoutShotsTestsIOS {
    static let programs = ["curl", "git", "Safari", "node", "ssh", "brew"]
    static let hosts = ["api.github.com", "registry.npmjs.org", "objects.githubusercontent.com", "ghcr.io", "1.1.1.1", "formulae.brew.sh"]
    static let row = G.touch
    static let inView = 13

    struct Scene: View {
        let position = TablePosition(offset: 511 * ReadoutShotsTestsIOS.row, viewport: CGFloat(ReadoutShotsTestsIOS.inView) * ReadoutShotsTestsIOS.row,
                                     rowHeight: ReadoutShotsTestsIOS.row, total: 1000)
        var body: some View {
            let viewport = CGFloat(ReadoutShotsTestsIOS.inView) * ReadoutShotsTestsIOS.row
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: "Connections").font(G.body).foregroundStyle(G.text)
                    Spacer()
                    TableReadout(position)
                }
                .padding(G.Space.s12)
                VStack(spacing: 0) {
                    ForEach(511..<524, id: \.self) { i in
                        HStack(spacing: G.Space.s8) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: ReadoutShotsTestsIOS.hosts[(i / 2) % 6]).font(G.body).foregroundStyle(G.text)
                                Text(verbatim: "\(ReadoutShotsTestsIOS.programs[i % 6]) · \(i % 5 == 0 ? 22 : 443)").font(G.small).foregroundStyle(G.text2)
                            }
                            Spacer()
                            VerdictPill(i % 7 != 3 ? .allowed : .denied)
                        }
                        .padding(.horizontal, G.Space.s12)
                        .frame(height: ReadoutShotsTestsIOS.row)
                        .overlay(alignment: .bottom) { Rectangle().fill(G.border).frame(height: G.Line.hair) }
                    }
                }
                .frame(height: viewport, alignment: .top)
                .overlay(alignment: .topTrailing) {
                    ScrollThumb(geometry: ScrollThumbGeometry(offset: 511 * ReadoutShotsTestsIOS.row, viewport: viewport,
                                                              content: 1000 * ReadoutShotsTestsIOS.row, track: viewport)) { _ in }
                }
            }
            .frame(width: 390, alignment: .topLeading)
            .background(G.card)
        }
    }

    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes.filter { !$0.largest })
    func readout(mode: ReviewShotsTestsIOS.Mode) throws {
        let folder = try #require(ReviewShotsTestsIOS.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let renderer = ImageRenderer(content: Scene().environment(\.colorScheme, mode.dark ? .dark : .light))
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-readout-\(mode.name).png"))
    }
}
#endif
