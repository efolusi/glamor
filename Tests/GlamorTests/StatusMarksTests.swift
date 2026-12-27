#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// StatusDot, IconTile and FormHeader, with komando's measurements: a dot of 8 (6 in small text) that VoiceOver skips because the
/// word beside it says the same; a tile whose glyph is fixed by its side (20 → 12, 28 and 32 → 16, 40 → 20, 48 → 24) with a quarter
/// of its side as its corner; a form's top with a 48 tile 12 before a title-l heading and an optional line under it.
struct StatusMarksTests {
    @Test func aTilesGlyphIsFixedByItsSide() {
        #expect(G.Tile.glyph(G.Tile.t20) == 12)
        #expect(G.Tile.glyph(G.Tile.t28) == 16)
        #expect(G.Tile.glyph(G.Tile.t32) == 16)
        #expect(G.Tile.glyph(G.Tile.t40) == 20)
        #expect(G.Tile.glyph(G.Tile.t48) == 24)
    }

    @Test func aDotIs8Or6InSmallText() {
        #expect(StatusDot(color: G.ok).size == 8)
        #expect(G.Dot.d6 == 6)
    }

    @Test func aFormHeaderWithoutASubtitleHasNone() {
        #expect(FormHeader(symbol: "server.rack", tint: G.accentFg, title: "Edit web-1").subtitle == nil)
        #expect(FormHeader(symbol: "server.rack", tint: G.accentFg, title: "New host", subtitle: "Add a server").subtitle == "Add a server")
    }

    struct Head: View {
        var body: some View {
            VStack(alignment: .leading) {
                FormHeader(symbol: "server.rack", tint: G.accentFg, title: "New host", subtitle: "Add a server to manage")
                HStack { StatusDot(color: G.ok); Text(verbatim: "Online") }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @MainActor
    @Test func theTitleIsAHeadingAndTheTileAndDotAreSkipped() async throws {
        let scene = HostedScene(Head(), size: CGSize(width: 480, height: 200))
        await scene.settle()
        let title = try #require(scene.node(named: "New host"), "the tree:\n\(scene.dump())")
        #expect(title.role == NSAccessibility.Role.staticText.rawValue || title.role == "AXHeading", "\(title.role)")
        #expect(scene.node(named: "Add a server to manage") != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "Online") != nil)
        let images = scene.nodes().filter { $0.role == NSAccessibility.Role.image.rawValue }
        #expect(images.isEmpty, "the tile and the dot are decoration: \(images.map(\.label))")
    }

    @MainActor
    @Test func theTitleSits12AfterA48Tile() async throws {
        let scene = HostedScene(Head(), size: CGSize(width: 480, height: 200))
        await scene.settle()
        let title = try #require(scene.node(named: "New host"), "the tree:\n\(scene.dump())")
        let subtitle = try #require(scene.node(named: "Add a server to manage"))
        // The header starts at the window's leading edge, so both lines start 48 (the tile) + 12 in.
        #expect(abs(title.frame.minX - subtitle.frame.minX) < 0.5, "title \(title.frame), subtitle \(subtitle.frame)")
        #expect(abs(title.frame.minX - (G.Tile.t48 + G.Space.s12)) < 1, "title \(title.frame)")
    }
}
#endif
