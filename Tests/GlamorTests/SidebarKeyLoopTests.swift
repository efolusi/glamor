#if os(macOS)
import Foundation
import Testing

/// Run 5 of v0.4.0 (522 PASS, 0 FAIL, 2 UNPROVEN): "Host" and "Doctor" "did not take keyboard focus". The same run's full Tab walk
/// listed both in order (`Home > Targets > Host > Database ...`, 28 stops), so no row had left the key loop. What differed was the
/// reading: a row that had been chosen and then not chosen again (Host after Home was pressed, every row after a fold and an unfold)
/// took Tab focus, but the tree named the focused element `AXGroup/AXHostingView ""`, and the check waited for the row's name. The
/// window itself is the owner's sitting; these keep the two halves from drifting: no sidebar row can leave the key loop in code, and
/// the check counts an unnamed stop by position and proves it with a key.
struct SidebarKeyLoopTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    private func body(of function: String, in text: String) throws -> String {
        let start = try #require(text.range(of: "func \(function)("), "no func \(function) in WindowCheck.swift")
        let rest = text[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n}\n")
        return String(rest[..<(end?.upperBound ?? rest.endIndex)])
    }

    // MARK: Every row stays in the key loop (the component)

    /// A row, a section header, the search button and the rail items are plain `Button`s with `SidebarItemStyle`. Nothing in the
    /// sidebar files may take a row out of the key loop (`focusable(false)`, `disabled`, `allowsHitTesting(false)`) or stand in for
    /// a button with a tap gesture, which macOS does not put in the Tab order.
    @Test func noSidebarRowLeavesTheKeyLoopInCode() throws {
        let files = ["Sidebar", "SidebarItem", "SidebarSectionBody", "SidebarSearch", "SidebarRailItem", "SidebarRail", "SidebarColumn"]
        for file in files {
            let text = try read("Sources/Glamor/macOS/\(file).swift")
            for banned in [".focusable(false)", ".disabled(", ".allowsHitTesting(false)", ".onTapGesture", ".focusEffectDisabled"] {
                #expect(!text.contains(banned), "\(file).swift has \(banned): a row would leave the Tab order")
            }
        }
        #expect(try read("Sources/Glamor/macOS/SidebarItem.swift").contains("Button(action: action)"))
        #expect(try read("Sources/Glamor/macOS/SidebarSectionBody.swift").contains("Button {"))
    }

    // MARK: The check reads an unnamed stop (the window check)

    /// The count: the stop after the last stop that read as a listed row is the next row of the reading order.
    @Test func theCheckCountsAnUnnamedStopByPosition() throws {
        let check = try read("scripts/window/WindowCheck.swift")
        #expect(check.contains("func rowByPosition(order: [String], anchor: Int, unnamedRun: Int) -> String?"))
        let walk = try body(of: "focusByKeyboard", in: check)
        #expect(walk.contains("holder(stop).contains(\"AXHostingView\")"), "only the bare hosting view is counted, not any unknown element")
        #expect(walk.contains("rowByPosition(order: order, anchor: known, unnamedRun: unnamedRun) == name"))
        #expect(walk.contains("byPosition: Bool"), "the caller is told the row was found by position")
        #expect(walk.contains(#"note("focus-read""#), "the NOTE keeps the finding: the tree did not name the focused row")
    }

    /// A count is not proof: the key is. Space on the stop fires the row's event, which the keys loop reads in the window title, so a
    /// stop that is not the row fails the line instead of passing it.
    @Test func theKeysStillProveTheRowWithItsEvent() throws {
        let check = try read("scripts/window/WindowCheck.swift")
        let keys = try body(of: "keysMode", in: check)
        #expect(keys.contains("t.windowTitle != before && t.windowTitle.contains(event)"))
        let sidebar = try body(of: "sidebarAKeys", in: check)
        #expect(sidebar.contains("holder(stop).contains(\"AXHostingView\")"))
        #expect(sidebar.contains("t.windowTitle.contains(last.lowercased())"), "the last row is proved by its event, not by the count alone")
    }

    /// The check still reports a row that Tab never reaches: UNPROVEN with the stops it visited, as before.
    @Test func aRowThatTabNeverReachesIsStillReported() throws {
        let check = try read("scripts/window/WindowCheck.swift")
        let walk = try body(of: "focusByKeyboard", in: check)
        #expect(walk.contains("return (false, visited, evidence, false)"))
        #expect(check.contains("does not take keyboard focus with Keyboard navigation"))
    }

    // MARK: A focused row is scrolled into view (the component, run 6)

    /// Run 6 of v0.4.0 tabbed to the last row of `sidebar-a`: it took focus at y 978 in a window that ends at 756. Run 7 found the
    /// reveal was wired inside the `ButtonStyle`, where `@Environment(\.isFocused)` never turns true (`SidebarFocusReadingTests`), so
    /// nothing scrolled. Every row's `Button` now carries `revealWhenFocused()`, which reads `@FocusState` (behaviour:
    /// `SidebarRevealBehaviourTests`).
    @Test func everyRowButtonAsksItsListToScrollItIntoViewWhenFocused() throws {
        for file in ["SidebarItem", "SidebarSectionBody", "SidebarRailItem", "SidebarSearch"] {
            let text = try read("Sources/Glamor/macOS/\(file).swift")
            #expect(text.contains(".revealWhenFocused()"), "\(file).swift: its Button asks the list to scroll it into view")
        }
        let style = try read("Sources/Glamor/macOS/SidebarItemStyle.swift")
        #expect(!style.contains("RevealWhenFocused"), "a ButtonStyle cannot read the button's focus; the modifier goes on the Button")
        let scroll = try read("Sources/Glamor/macOS/SidebarScroll.swift")
        #expect(scroll.contains("ScrollViewReader"))
        #expect(scroll.contains("proxy.scrollTo($0)"), "no anchor: the least scroll that shows the row")
        #expect(scroll.contains(".onChange(of: isFocused)"))
        #expect(scroll.contains("@FocusState private var isFocused"))
        #expect(!scroll.contains("@Environment(\\.isFocused)"), "the environment value never turns true under a custom ButtonStyle")
        #expect(scroll.contains(".id(rowID)"))
        #expect(!scroll.contains("LazyVStack"))
    }

    @Test func bothSidebarListsUseTheRevealingScroll() throws {
        for file in ["Sidebar", "SidebarColumn"] {
            let text = try read("Sources/Glamor/macOS/\(file).swift")
            #expect(text.contains("SidebarScroll {"), "\(file).swift scrolls its rows with SidebarScroll")
            #expect(!text.contains("ScrollView {"), "\(file).swift has a bare ScrollView: a focused row would stay out of sight")
        }
    }

    /// The check proves it for every row of the walk, not only the last: each Tab stop of `sidebar-a` is measured against the window.
    @Test func theCheckMeasuresEveryTabStopAgainstTheWindow() throws {
        let check = try read("scripts/window/WindowCheck.swift")
        #expect(check.contains("var revealsFocus: Bool = false"))
        #expect(check.contains("revealsFocus: true"))
        let keys = try body(of: "keysMode", in: check)
        #expect(keys.contains("t.scene.revealsFocus"))
        #expect(keys.contains("every Tab stop is inside the window frame"))
    }
}
#endif
