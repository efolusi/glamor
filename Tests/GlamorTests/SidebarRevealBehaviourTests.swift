#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// Run 7 of v0.4.0: in `sidebar-a` the rows from "Snippet" to "Agent" sat below the window bottom and nothing scrolled when
/// keyboard focus moved. This hosts the real `Sidebar`, `SidebarSection` and `SidebarItem` in a hosting view of the window's own
/// height (`G.Height.windowMin`), moves focus through every row, and reads each row's place against the scroll view's viewport
/// and the scroll view's offset after each move. The window is never ordered on screen. Focus moves through `@FocusState`, the
/// state a Tab key moves; a real Tab key needs a key window, which the window check proves on a built app.
@MainActor
struct SidebarRevealBehaviourTests {
    @Observable final class Rows {
        var frames: [String: CGRect] = [:]
        var setFocus: ((String?) -> Void)?
    }

    static let sections: [(title: String, rows: [String])] = [
        ("Targets", ["Host", "Database", "Cache", "Queue", "Storage", "Cluster", "Registry", "VPN", "Cloud"]),
        ("Across types", ["Copy", "Tunnel", "Sessions"]),
        ("Komando's own", ["Snippet", "Credential", "Group", "Policy", "About komando", "Audit", "Doctor", "Agent"]),
    ]
    static let walk = ["Home"] + sections.flatMap(\.rows)

    struct Harness: View {
        let rows: Rows
        @State var width = G.Width.sidebar
        @State var selection = "Home"
        @FocusState var focus: String?

        func item(_ name: String) -> some View {
            SidebarItem(name, symbol: "circle", isSelected: selection == name) { selection = name }
                .focused($focus, equals: name)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("window")) } action: { rows.frames[name] = $0 }
        }

        var body: some View {
            Sidebar(width: $width, onHide: {}) {
                SidebarSearch(action: {})
            } content: {
                item("Home")
                ForEach(SidebarRevealBehaviourTests.sections, id: \.title) { section in
                    SidebarSection(section.title, isExpanded: .constant(true)) {
                        ForEach(section.rows, id: \.self) { item($0) }
                    }
                }
            } footer: {
                SidebarItem("Settings", symbol: "gearshape", isSelected: false) {}
            }
            .coordinateSpace(name: "window")
            .onAppear { rows.setFocus = { focus = $0 } }
        }
    }

    func settle(_ view: NSView) async {
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(50))
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
        }
    }

    func scrollViews(_ v: NSView) -> [NSScrollView] {
        ((v as? NSScrollView).map { [$0] } ?? []) + v.subviews.flatMap { scrollViews($0) }
    }

    @Test func everyFocusedRowIsInsideTheScrollViewportAtTheWindowHeight() async throws {
        try FocusEnvironment.require()
        let rows = Rows()
        let view = NSHostingView(rootView: Harness(rows: rows))
        let size = CGSize(width: G.Width.sidebar, height: G.Height.windowMin)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(origin: .zero, size: size)
        await settle(view)
        let scroll = try #require(scrollViews(view).first, "the sidebar has one scroll view")
        let viewport = view.convert(scroll.bounds, from: scroll)
        let last = try #require(rows.frames["Agent"])
        #expect(last.maxY > viewport.maxY, "the harness is tall enough that the last row starts below the fold: row \(last), viewport \(viewport)")

        var misses: [String] = []
        // Tab down the list, then Shift+Tab back up: the row that takes focus is in view in both directions.
        for name in Self.walk + Self.walk.reversed() {
            rows.setFocus?(name)
            await settle(view)
            let row = try #require(rows.frames[name])
            let inside = row.minY >= viewport.minY - 0.5 && row.maxY <= viewport.maxY + 0.5
            if !inside { misses.append("\(name) y \(row.minY)..\(row.maxY) offset \(scroll.contentView.bounds.origin.y), viewport \(viewport.minY)..\(viewport.maxY)") }
        }
        #expect(misses.isEmpty, "rows that took focus and stayed outside the viewport: \(misses)")
        #expect(scroll.contentView.bounds.origin.y <= G.Row.listInset + 0.5, "back at the first row the list is back at the top (less the list's own inset)")
    }
}
#endif
