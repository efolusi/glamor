#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The DataTable (komando's approved table, moved into Glamor): a click on a header sorts by it and a second click turns the order
/// around; text sorts the way Finder sorts names (numbers by value, nil last as NULL); ↑ ↓ Home End move the selection and stay
/// inside the list; 1000 rows mount lazily; VoiceOver reads each header as a heading with its sort state, and each row as a button.
struct DataTableTests {
    // MARK: Sort

    @Test func aClickOnTheSortedColumnTurnsTheOrderAround() {
        let up = DataTableSort(column: "Name")
        #expect(up.toggled("Name") == DataTableSort(column: "Name", ascending: false))
        #expect(up.toggled("Name").toggled("Name") == up)
    }

    @Test func aClickOnAnotherColumnSortsUpByIt() {
        let down = DataTableSort(column: "Name", ascending: false)
        #expect(down.toggled("Size") == DataTableSort(column: "Size", ascending: true))
    }

    @Test func textSortsWithNumbersByValueAsFinderDoes() {
        let keys: [String?] = ["web-10", "web-2", "Web-1", "db"]
        #expect(DataTableSort.order(keys, ascending: true) == [3, 2, 1, 0])
        #expect(DataTableSort.order(keys, ascending: false) == [0, 1, 2, 3])
    }

    @Test func anEmptyValueSortsLastInBothDirections() {
        let keys: [String?] = [nil, "b", nil, "a"]
        #expect(DataTableSort.order(keys, ascending: true) == [3, 1, 0, 2])
        #expect(DataTableSort.order(keys, ascending: false) == [1, 3, 0, 2])
    }

    @Test func equalValuesKeepTheirOrder() {
        let keys: [String?] = ["x", "a", "x", "a", "x"]
        #expect(DataTableSort.order(keys, ascending: true) == [1, 3, 0, 2, 4])
        #expect(DataTableSort.order(keys, ascending: false) == [0, 2, 4, 1, 3])
    }

    struct Row: Identifiable, Equatable {
        let id: Int
        let name: String?
    }

    @Test func applyingASortToAThousandRowsGivesEveryRowOnceInOrder() {
        // A fixed scramble (multiplying by a number prime to 1000), so the run is the same every time.
        let rows = (0..<1000).map { Row(id: $0, name: $0 % 97 == 0 ? nil : "host-\(($0 * 389) % 1000)") }
        let sorted = DataTableSort(column: "Name").apply(rows) { row, _ in row.name }
        #expect(Set(sorted.map(\.id)) == Set(rows.map(\.id)))
        let named = sorted.prefix { $0.name != nil }
        #expect(named.count == rows.filter { $0.name != nil }.count, "every nil is after every name")
        let numbers = named.map { Int($0.name!.dropFirst("host-".count))! }
        #expect(numbers == numbers.sorted(), "host-2 before host-10")
    }

    // MARK: Keys

    @Test func downFromNothingTakesTheFirstRowAndUpFromNothingTheLast() {
        #expect(DataTableKeys.next(.down, from: nil, count: 5) == 0)
        #expect(DataTableKeys.next(.up, from: nil, count: 5) == 4)
    }

    @Test func theArrowsStopAtTheEnds() {
        #expect(DataTableKeys.next(.down, from: 4, count: 5) == 4)
        #expect(DataTableKeys.next(.up, from: 0, count: 5) == 0)
        #expect(DataTableKeys.next(.down, from: 1, count: 5) == 2)
        #expect(DataTableKeys.next(.up, from: 3, count: 5) == 2)
    }

    @Test func homeAndEndJumpToTheFirstAndLastRow() {
        #expect(DataTableKeys.next(.first, from: 3, count: 1000) == 0)
        #expect(DataTableKeys.next(.last, from: 3, count: 1000) == 999)
    }

    @Test func pageKeysMoveByAPageAndStopAtTheEnds() {
        #expect(DataTableKeys.next(.pageDown, from: 0, count: 1000) == DataTableKeys.page)
        #expect(DataTableKeys.next(.pageDown, from: 995, count: 1000) == 999)
        #expect(DataTableKeys.next(.pageUp, from: 3, count: 1000) == 0)
    }

    @Test func anEmptyTableHasNothingToSelect() {
        for move in [DataTableKeys.Move.up, .down, .first, .last, .pageUp, .pageDown] {
            #expect(DataTableKeys.next(move, from: nil, count: 0) == nil)
        }
    }

    // MARK: Sizes

    @Test func theRowsAre32HighOr28DenseUnderA28Header() {
        #expect(DataTableMetric.header == G.Height.tableHeader)
        #expect(DataTableMetric.row(dense: false) == G.Height.row32)
        #expect(DataTableMetric.row(dense: true) == G.Height.control28)
        #expect(DataTableMetric.cellPadding == G.Space.s12)
    }

    // MARK: Mounted

    struct Table: View {
        @State var sort: DataTableSort? = DataTableSort(column: "Name")
        @State var selection: Int?
        let rows = (0..<1000).map { Row(id: $0, name: "host-\($0)") }
        var body: some View {
            VStack(spacing: 0) {
                DataTable(columns: [DataTableColumn(title: "Name"), DataTableColumn(title: "ID", width: 96, alignment: .trailing)],
                          items: rows, selection: $selection, sort: $sort) { row in
                    Text(verbatim: row.name ?? "")
                    Text(verbatim: "\(row.id)")
                }
                Text(verbatim: "sort: \(sort?.column ?? "-") \(sort?.ascending == true ? "up" : "down")")
                Text(verbatim: "selected: \(selection.map(String.init) ?? "-")")
            }
        }
    }

    @MainActor
    @Test func aThousandRowsMountLazilyAndTheHeaderIsASortedHeading() async throws {
        let scene = HostedScene(Table(), size: CGSize(width: 640, height: 480))
        await scene.settle()
        let header = try #require(scene.node(named: "Name", role: .button), "the tree:\n\(scene.dump())")
        #expect(header.value == GlamorText.string(.tableSortedUp), "the sorted column says so: \(header.value)")
        let rows = scene.nodes().filter { $0.isButton && $0.name.hasPrefix("host-") }
        #expect(!rows.isEmpty, "the first rows are in the tree:\n\(scene.dump())")
        #expect(rows.count < 100, "rows off screen are not built: \(rows.count)")
    }

    @MainActor
    @Test func pressingTheSortedHeaderTurnsTheOrderAround() async throws {
        let scene = HostedScene(Table(), size: CGSize(width: 640, height: 480))
        await scene.settle()
        let header = try #require(scene.node(named: "Name", role: .button), "the tree:\n\(scene.dump())")
        #expect(scene.press(header))
        await scene.settle()
        #expect(scene.node(named: "sort: Name down") != nil, "the tree:\n\(scene.dump())")
    }

    @MainActor
    @Test func pressingARowSelectsIt() async throws {
        let scene = HostedScene(Table(), size: CGSize(width: 640, height: 480))
        await scene.settle()
        let row = try #require(scene.nodes().first { $0.isButton && $0.name.hasPrefix("host-2") }, "the tree:\n\(scene.dump())")
        #expect(scene.press(row))
        await scene.settle()
        #expect(scene.node(named: "selected: 2") != nil, "the tree:\n\(scene.dump())")
    }

    // MARK: Position readout

    /// A table in a 416 viewport (13 rows of 32) under a section head that shows its readout, as Zoyya's connection list does.
    struct ReadoutTable: View {
        let count: Int
        @State var position: TablePosition?
        var body: some View {
            let rows = (0..<count).map { Row(id: $0, name: "host-\($0)") }
            VStack(spacing: 0) {
                HStack { Text(verbatim: "Connections"); TableReadout(position) }
                DataTable(columns: [DataTableColumn(title: "Name")], items: rows, selection: .constant(nil), position: $position) { row in
                    Text(verbatim: row.name ?? "")
                }
                .frame(height: DataTableMetric.header + G.Line.hair + 416)
            }
        }
    }

    @MainActor
    @Test func aThousandRowsReadTheirPositionAndItFollowsTheScroll() async throws {
        let scene = HostedScene(ReadoutTable(count: 1000), size: CGSize(width: 640, height: 520))
        await scene.settle()
        #expect(scene.node(named: TablePosition(first: 0, last: 12, total: 1000).spoken()) != nil, "the readout names the rows in view:\n\(scene.dump())")
        let scroll = try #require(scene.scrollViews().first)
        scroll.contentView.scroll(to: CGPoint(x: 0, y: 511 * 32))
        scroll.reflectScrolledClipView(scroll.contentView)
        await scene.settle()
        #expect(scene.node(named: TablePosition(first: 511, last: 523, total: 1000).spoken()) != nil, "after a scroll to row 512:\n\(scene.dump())")
    }

    @MainActor
    @Test func fewerThanAThousandRowsShowNoReadout() async throws {
        let scene = HostedScene(ReadoutTable(count: 999), size: CGSize(width: 640, height: 520))
        await scene.settle()
        #expect(!scene.nodes().contains { $0.name.contains("999") }, "the tree:\n\(scene.dump())")
    }
}
#endif
