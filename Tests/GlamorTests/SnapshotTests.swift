#if os(macOS)
import AppKit
import Glamor
import SwiftUI
import Testing

/// Renders the gallery scenes to PNG, in light and dark, at a phone and a desktop width (GL83), and checks each against its
/// baseline in Tests/GlamorTests/Baselines (see SnapshotBaseline for the three switches and Baselines/README.md).
/// Scenes: `kit` is a list with a selected and a focused row, a focused primary button, the Pro, Soon and Up
/// marks and three ProgressBars; `marks` is the Pro and Soon marks on the window ground and on a card. A normal `swift test` skips all of it.
@MainActor
struct SnapshotTests {
    /// The two widths, in points: a phone (390, the width of an iPhone 12 to 16) and a window.
    static let widths: [(name: String, points: CGFloat)] = [("phone", 390), ("desktop", 960)]
    static let scenes = ["kit", "marks"]

    /// One look of a scene: light or dark, at a width. Swift Testing takes two argument lists, so the two go in one value.
    struct Look: Sendable, CustomTestStringConvertible {
        var dark: Bool
        var width: String
        var testDescription: String { "\(dark ? "dark" : "light"), \(width)" }
    }
    static let looks = [false, true].flatMap { dark in widths.map { Look(dark: dark, width: $0.name) } }

    private func scene(_ name: String, width: CGFloat) -> AnyView {
        switch name {
        case "marks": AnyView(marks(width: width))
        default: AnyView(kit(width: width))
        }
    }

    private func marks(width: CGFloat) -> some View {
        @ViewBuilder var rows: some View {
            HStack(spacing: G.Space.s8) { Text("Sync"); Pill(mark: .pro) }
            HStack(spacing: G.Space.s8) { Text("Approvals"); Pill(mark: .soon) }
        }
        return VStack(alignment: .leading, spacing: G.Space.s16) {
            rows
            VStack(alignment: .leading, spacing: G.Space.s16) { rows }
                .padding(G.Space.s16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
        }
        .textStyle(.body)
        .foregroundStyle(G.text)
        .padding(G.Space.s24)
        .frame(width: width, alignment: .topLeading)
        .background(G.panel)
    }

    /// What this scene leaves out on purpose: the Deploy glass button, the segmented control, the theme switch and the search
    /// field. ImageRenderer cannot draw them reliably: the search field comes out as its yellow "cannot draw this" bar with a
    /// no-entry sign, and the other three come out as empty boxes or not at all when they are the first thing rendered in the
    /// process. A baseline that holds the renderer's error picture, or that changes with the order of the cases, proves nothing.
    /// They are pictured in a real window instead (GL100): scripts/check-window.sh, scene `appkit`, mode `picture`, with
    /// Baselines/mac-appkit-light.png and mac-appkit-dark.png (see Baselines/README.md).
    private func kit(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: G.Space.s16) {
            CardList {
                ListRow(action: {}) { Text("web-1") }
                ListRow(selected: true, action: {}) { Text("db-primary (selected)") }
                Text("cache-eu (focused)").rowLook(focus: true, height: G.Height.row40 - 2 * G.Row.cardInset)
                ListRow(action: {}) { Text("queue-3") }
            }
            HStack(spacing: G.Space.s16) {
                Button("Save") {}.primaryButton()
                    .focusRingCapsule(isFocused: true)
                Button("Cancel") {}.secondaryButton()
            }
            HStack(spacing: G.Space.s8) { Pill(mark: .pro); Pill(mark: .soon); Pill(text: "Up", color: G.ok) }
            VStack(alignment: .leading, spacing: G.Space.s8) {
                ProgressBar(value: 0.6)
                ProgressBar(value: 0.9, tone: G.warn)
                ProgressBar(value: 1, tone: G.ok)
            }
        }
        .textStyle(.body)
        .foregroundStyle(G.text)
        .padding(G.Space.s24)
        .frame(width: width)
        .background(G.panel)
    }

    @Test(.enabled(if: SnapshotBaseline.wanted), arguments: SnapshotTests.scenes, SnapshotTests.looks)
    func gallery(scene name: String, look: Look) throws {
        let dark = look.dark, width = look.width
        let points = try #require(Self.widths.first { $0.name == width }).points
        var data: Data?
        NSAppearance(named: dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: scene(name, width: points).environment(\.colorScheme, dark ? .dark : .light))
            // One pixel to a point: the baselines stay small (Baselines/README.md).
            renderer.scale = 1
            if let image = renderer.nsImage, let tiff = image.tiffRepresentation {
                data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            }
        }
        try SnapshotBaseline.check(try #require(data), named: "mac-\(name)-\(dark ? "dark" : "light")-\(width)")
    }
}
#endif
