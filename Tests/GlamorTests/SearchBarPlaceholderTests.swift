#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// GL103 (kind 3, integration): the `SearchBar` mounted in a real `NSHostingView` inside a real `NSWindow`, and the colour its
/// placeholder is given read off the real `NSTextField`, in the four modes. A source-text test could not catch this defect: GL18's
/// text test passed while the real window drew the system grey (1.65:1 light, 1.18:1 dark), because SwiftUI drops a colour set on
/// the prompt. The picture of the real window is the window check (`scripts/check-window.sh`, line "placeholder").
/// macOS only: the system placeholder colour is drawn by AppKit's text field cell; the iOS `SearchBar` has no such cell.
@MainActor
struct SearchBarPlaceholderTests {
    private struct Harness: View {
        @State private var text = ""
        var body: some View {
            SearchBar(placeholder: "Search hosts", text: $text).padding(12)
        }
    }

    private func textFields(in view: NSView) -> [NSTextField] {
        ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap { textFields(in: $0) }
    }

    @Test(arguments: ColorMeasure.allModes) func thePlaceholderCellIsGivenThePlaceholderToken(mode: (Bool, Bool)) async throws {
        let scene = HostedScene(Harness(), size: CGSize(width: 320, height: 80))
        await scene.settle()
        await scene.settle()
        let field = try #require(textFields(in: scene.host).first { $0.placeholderAttributedString != nil || $0.placeholderString != nil })
        let placeholder = try #require(field.placeholderAttributedString, "the field has no attributed placeholder")
        #expect(placeholder.string == "Search hosts")
        let drawn = try #require(placeholder.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor,
                                 "the placeholder has no colour of its own: the cell draws the system grey")
        let (dark, high) = mode
        let want = ColorMeasure.rgb(G.placeholder, dark: dark, high: high)
        let got = ColorMeasure.rgb(Color(nsColor: drawn), dark: dark, high: high)
        #expect(abs(got.0 - want.0) < 0.004 && abs(got.1 - want.1) < 0.004 && abs(got.2 - want.2) < 0.004,
                "dark=\(dark) high=\(high): drawn \(got), G.placeholder \(want)")
        #expect(ColorMeasure.ratio(Color(nsColor: drawn), G.field, dark: dark, high: high) >= 4.5, "dark=\(dark) high=\(high)")
    }
}
#endif
