#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// GL81, kind 3: the sidebar mounted with its real neighbours, as an app mounts it: `Sidebar` holding a `SidebarSearch`, a
/// `SidebarItem`, two `SidebarSection`s of `SidebarItem`s and, in the footer, a `SidebarItem` and a `ProfileCard`, all in a
/// hosting view of the window's own height. What is asserted is read from the accessibility tree and the laid-out frames (names,
/// the selected trait, order, sizes), never from source text; the unit tests keep each part's own words and fills.
@MainActor
struct SidebarIntegrationTests {
    static let profile = "Alex, Local · on this Mac"

    struct App: View {
        var rowsPerSection = 3
        @State var width = G.Width.sidebar
        @State var selection = "Home"
        @State var targetsOpen = true
        @State var ownOpen = true

        func item(_ name: String) -> some View {
            SidebarItem(name, symbol: "circle", isSelected: selection == name) { selection = name }
        }

        var body: some View {
            Sidebar(width: $width, onHide: {}) {
                SidebarSearch(action: {})
            } content: {
                item("Home")
                SidebarSection("Targets", isExpanded: $targetsOpen) {
                    ForEach(0..<rowsPerSection, id: \.self) { item("Target \($0)") }
                }
                SidebarSection("Komando's own", isExpanded: $ownOpen) {
                    ForEach(0..<rowsPerSection, id: \.self) { item("Own \($0)") }
                }
            } footer: {
                VStack(spacing: G.Row.gap) {
                    SidebarItem("Settings", symbol: "gearshape", isSelected: false) {}
                    ProfileCard(name: "Alex", detail: "Local · on this Mac") { Text(verbatim: "menu") }
                }
            }
        }
    }

    private func mount(rowsPerSection: Int = 3) async -> HostedScene<App> {
        let scene = HostedScene(App(rowsPerSection: rowsPerSection), size: CGSize(width: G.Width.sidebar, height: G.Height.windowMin))
        await scene.settle()
        return scene
    }

    private func names(_ nodes: [HostedScene<App>.Node]) -> [String] { nodes.map(\.label) }

    // MARK: What is reachable, in the order a keyboard visits it

    /// Hide, Search, every row top to bottom with the section headers where they stand, the footer's rows. A part that left the tree
    /// (an element hidden by a wrong modifier on a neighbour) or stood in another place fails here, not in a unit test of its own.
    @Test func theButtonsAreReachableInTheVisualOrderWithTheirOwnNames() async throws {
        let scene = await mount()
        let expected = [GlamorText.string(.sidebarHide), GlamorText.string(.searchTitle), "Home",
                        "Targets", "Target 0", "Target 1", "Target 2",
                        "Komando's own", "Own 0", "Own 1", "Own 2", "Settings", Self.profile]
        #expect(names(scene.buttons()) == expected, "the tree:\n\(scene.dump())")
    }

    @Test func theSidebarIsOneNamedGroupAtTheSidebarWidthAndTheWindowHeight() async throws {
        let scene = await mount()
        let group = try #require(scene.node(named: GlamorText.string(.sidebarLabel)), "the tree:\n\(scene.dump())")
        #expect(abs(group.frame.width - G.Width.sidebar) < 0.5, "frame \(group.frame)")
        #expect(abs(group.frame.height - G.Height.windowMin) < 0.5, "frame \(group.frame)")
    }

    /// The footer is pinned: its last row ends the list's inset above the window's bottom edge, under the hairline, whatever the list holds.
    @Test func theProfileCardIsPinnedToTheBottomAndEveryRowIsTheRowHeightInsideTheListInset() async throws {
        let scene = await mount(rowsPerSection: 12)
        let card = try #require(scene.node(named: Self.profile), "the tree:\n\(scene.dump())")
        #expect(abs(card.frame.maxY - (G.Height.windowMin - G.Row.listInset)) < 0.5, "card \(card.frame)")
        #expect(abs(card.frame.height - G.Height.row52) < 0.5, "a two-line row: \(card.frame)")
        #expect(abs(card.frame.width - (G.Width.sidebar - 2 * G.Row.listInset)) < 0.5, "the card fills the footer: \(card.frame)")
        let home = try #require(scene.node(named: "Home"))
        #expect(abs(home.frame.height - G.Row.oneLine) < 0.5, "a place is one line: \(home.frame)")
    }

    /// A row keeps the list's inset on both sides of the list's visible area. That area is the sidebar's width less the scroll bar's
    /// own gutter: none with the overlay style (a trackpad), the scroller's width with the legacy style (a mouse, or "Always" in
    /// System Settings, and the GitHub-hosted runner, which has no trackpad). The inset is the same in both; the row never runs
    /// under the scroll bar. The test reads the style the machine has, so a laptop runs the overlay case and the hosted runner the
    /// legacy one (run 46244864710 read a row 223 wide where the overlay style gives 240). A process cannot be switched from one
    /// style to the other and back, so the other style is not forced here.
    @Test func everyRowKeepsTheListInsetOnBothSidesOfTheVisibleListWhateverTheScrollBarStyle() async throws {
        let scene = await mount(rowsPerSection: 12)
        let scroll = try #require(scene.scrollViews().first, "the list is a scroll view")
        let gutter = scroll.scrollerStyle == .legacy ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        let visible = scroll.contentView.convert(scroll.contentView.bounds, to: scene.host)
        let style = scroll.scrollerStyle.rawValue
        #expect(abs(visible.width - (G.Width.sidebar - gutter)) < 0.5, "style \(style): the visible list is the sidebar less the gutter: \(visible), gutter \(gutter)")
        let home = try #require(scene.node(named: "Home"))
        #expect(abs(home.frame.minX - (visible.minX + G.Row.listInset)) < 0.5, "style \(style): inset on the leading side: \(home.frame), list \(visible)")
        #expect(abs(home.frame.maxX - (visible.maxX - G.Row.listInset)) < 0.5, "style \(style): inset on the trailing side: \(home.frame), list \(visible)")
    }

    /// About 35 rows do not fit 680 points, and the rows below the fold are in the tree anyway (a lazy stack would have dropped them),
    /// below the window's bottom edge. The tree lists the footer after every row, whatever the rows' place on screen: the order a
    /// keyboard walks (the footer is its own focus section). The scroll bars' own unnamed buttons are left out.
    @Test func rowsBelowTheFoldAreStillInTheTreeAndTheFooterIsListedAfterThemAll() async throws {
        let scene = await mount(rowsPerSection: 16)
        let listed = scene.nodes().filter { $0.isButton && !$0.label.isEmpty }.map(\.label)
        let last = try #require(scene.node(named: "Own 15"), "a row below the fold left the tree:\n\(scene.dump())")
        #expect(last.frame.maxY > G.Height.windowMin, "the fixture is long enough to fold: \(last.frame)")
        #expect(Array(listed.suffix(2)) == ["Settings", Self.profile], "the footer is listed last: \(listed)")
        #expect(listed.firstIndex(of: "Own 15")! < listed.firstIndex(of: "Settings")!, "every row before the footer: \(listed)")
        #expect(scene.scrollViews().count == 1, "the list is the one scroll view")
    }

    // MARK: What a press does

    @Test func theChosenRowSaysSelectedAndPressingAnotherMovesIt() async throws {
        let scene = await mount()
        func chosen() -> [String] { scene.buttons().filter(\.isSelected).map(\.label) }
        #expect(chosen() == ["Home"], "the tree:\n\(scene.dump())")
        let target = try #require(scene.node(named: "Target 1"))
        #expect(scene.press(target), "the row has no press action")
        await scene.settle()
        #expect(chosen() == ["Target 1"], "the tree:\n\(scene.dump())")
    }

    /// A folded section's rows leave the tree and the Tab order, its header says so, and opening it brings them back.
    @Test func foldingASectionRemovesItsRowsFromTheTreeAndOpeningBringsThemBack() async throws {
        let scene = await mount()
        let header = try #require(scene.node(named: "Targets"))
        #expect(header.value == GlamorText.string(.sidebarExpanded), "the tree:\n\(scene.dump())")
        #expect(scene.press(header))
        await scene.settle()
        let folded = names(scene.buttons())
        #expect(!folded.contains { $0.hasPrefix("Target ") }, "folded rows are still reachable: \(folded)")
        #expect(folded.contains("Own 0"), "the other section is untouched: \(folded)")
        let closed = try #require(scene.node(named: "Targets"))
        #expect(closed.value == GlamorText.string(.sidebarCollapsed), "the tree:\n\(scene.dump())")
        #expect(scene.press(closed))
        await scene.settle()
        #expect(names(scene.buttons()).contains("Target 2"))
    }
}
#endif
