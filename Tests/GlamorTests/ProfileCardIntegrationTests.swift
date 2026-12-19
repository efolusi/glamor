#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// GL81, kind 3: the profile card mounted where an app puts it. The row style stands in the footer of `Sidebar` (see
/// `SidebarIntegrationTests`); this is the avatar style in the footer of `SidebarRail`, beside a `SidebarColumn` with its own
/// rows, the narrow window's two halves in one hosting view. Asserted from the accessibility tree and the laid-out frames.
@MainActor
struct ProfileCardIntegrationTests {
    static let profile = "Alex, Local · on this Mac"

    static let registry = PlaceRegistry(
        home: Place(id: "home", title: "Home", symbol: "house"),
        sections: [
            PlaceSection(id: "targets", title: "Targets", shortTitle: "Targets", symbol: "scope",
                         places: [Place(id: "host", title: "Host", symbol: "desktopcomputer")]),
            PlaceSection(id: "across", title: "Across types", shortTitle: "Across", symbol: "square.on.square",
                         places: [Place(id: "copy", title: "Copy", symbol: "doc.on.doc")]),
        ],
        settings: Place(id: "settings", title: "Settings", symbol: "gearshape"))

    struct NarrowWindow: View {
        @State var area = "home"
        var body: some View {
            HStack(spacing: 0) {
                SidebarRail(registry: ProfileCardIntegrationTests.registry, area: $area) {
                    ProfileCard(name: "Alex", detail: "Local · on this Mac", style: .avatar) { Text(verbatim: "menu") }
                }
                SidebarColumn("Targets") {
                    SidebarSearch(action: {})
                    SidebarItem("Host", symbol: "desktopcomputer", isSelected: false) {}
                }
            }
        }
    }

    private func mount() async -> HostedScene<NarrowWindow> {
        let scene = HostedScene(NarrowWindow(), size: CGSize(width: G.Width.sidebar, height: G.Height.windowMin))
        await scene.settle()
        return scene
    }

    /// The rail reads Home, each section by its short title, Settings, then the person, top to bottom: the avatar is the last stop of the rail.
    @Test func theAvatarIsOneButtonNamedByNameAndDetailAndTheLastStopOfTheRail() async throws {
        let scene = await mount()
        let rail = scene.buttons().filter { $0.frame.minX < G.Width.rail }.map(\.label)
        #expect(rail == ["Home", "Targets", "Across", "Settings", Self.profile], "the tree:\n\(scene.dump())")
    }

    /// A 44 point square, centred in the 72 wide rail and the list's inset above the window's bottom edge; each area is a 52 high target.
    @Test func theAvatarIsA44TargetCentredInTheRailAndEveryAreaIs52High() async throws {
        let scene = await mount()
        let avatar = try #require(scene.node(named: Self.profile), "the tree:\n\(scene.dump())")
        #expect(abs(avatar.frame.width - G.Height.toolbar) < 0.5 && abs(avatar.frame.height - G.Height.toolbar) < 0.5, "avatar \(avatar.frame)")
        #expect(abs(avatar.frame.midX - G.Width.rail / 2) < 0.5, "centred in the rail: \(avatar.frame)")
        #expect(abs(avatar.frame.maxY - (G.Height.windowMin - G.Row.listInset)) < 0.5, "pinned to the bottom: \(avatar.frame)")
        for name in ["Home", "Targets", "Across", "Settings"] {
            let area = try #require(scene.node(named: name))
            #expect(abs(area.frame.height - G.Height.row52) < 0.5 && area.frame.height >= 44, "\(name) \(area.frame)")
            #expect(abs(area.frame.width - (G.Width.rail - 2 * G.Row.cardInset)) < 0.5, "\(name) \(area.frame)")
        }
        let first = try #require(scene.node(named: "Home"))
        #expect(first.frame.minY >= G.Height.trafficLights, "the first area starts under the traffic lights: \(first.frame)")
    }

    /// The initial and the chevron are inside the card's frame and read nowhere: VoiceOver reads the card once.
    @Test func theCardsInitialAndLinesAreNotReadASecondTime() async throws {
        let scene = await mount()
        let avatar = try #require(scene.node(named: Self.profile))
        let inside = scene.nodes().filter { $0.element !== avatar.element && avatar.frame.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
        #expect(inside.filter { !$0.name.isEmpty }.isEmpty, "named elements inside the card: \(inside.map(\.name))")
    }

    /// The rail's chosen area is the one the rail is told, and pressing another moves it, with the column beside it left alone.
    @Test func pressingAnAreaMovesTheSelectedTraitAndTheColumnKeepsItsOwnRows() async throws {
        let scene = await mount()
        func chosen() -> [String] { scene.buttons().filter(\.isSelected).map(\.label) }
        #expect(chosen() == ["Home"], "the tree:\n\(scene.dump())")
        #expect(scene.press(try #require(scene.node(named: "Across"))))
        await scene.settle()
        #expect(chosen() == ["Across"], "the tree:\n\(scene.dump())")
        let column = scene.buttons().filter { $0.frame.minX >= G.Width.rail }.map(\.label)
        #expect(column == [GlamorText.string(.searchTitle), "Host"], "the column: \(column)")
        let host = try #require(scene.node(named: "Host"))
        #expect(host.frame.minX >= G.Width.rail && host.frame.maxX <= G.Width.sidebar, "the row stays inside the 184 column: \(host.frame)")
    }
}
#endif
