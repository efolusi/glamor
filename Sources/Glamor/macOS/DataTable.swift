#if os(macOS)
import SwiftUI

/// One column of a `DataTable`: its title, a fixed width (nil takes the room left), how its header and cells align, and whether a
/// click on its header sorts. The title is also the column's name in a `DataTableSort` and its identity: titles are unique in one table.
public struct DataTableColumn {
    public let title: String
    /// The whole cell, its 12 of padding on each side included (a 16 lock column is 16 + 24).
    public var width: CGFloat?
    public var alignment: Alignment
    /// False for a column a click on the header must not sort (an icon column, the ⋯ column).
    public var sortable: Bool

    public init(title: String, width: CGFloat? = nil, alignment: Alignment = .leading, sortable: Bool = true) {
        self.title = title
        self.width = width
        self.alignment = alignment
        self.sortable = sortable
    }
}

/// The column a DataTable is sorted by, and which way. The app sorts its items (`apply`); the table shows the chevron and turns the
/// order around on a second click.
public struct DataTableSort: Equatable, Sendable {
    public var column: String
    public var ascending: Bool

    public init(column: String, ascending: Bool = true) {
        self.column = column
        self.ascending = ascending
    }

    /// A click on `column`'s header: the same column turns the order around, another sorts ascending by it.
    public func toggled(_ column: String) -> DataTableSort {
        column == self.column ? DataTableSort(column: column, ascending: !ascending) : DataTableSort(column: column)
    }

    /// `items` in this order, by the text `key` gives for an item in this column.
    public func apply<Item>(_ items: [Item], key: (Item, String) -> String?) -> [Item] {
        Self.order(items.map { key($0, column) }, ascending: ascending).map { items[$0] }
    }

    /// The indices of `keys` in sorted order. Text compares as Finder compares names (case aside, numbers by value: "web-2" before
    /// "web-10"); nil sorts last in both directions, as NULL does; equal keys keep their order.
    public static func order(_ keys: [String?], ascending: Bool) -> [Int] {
        keys.indices.sorted { a, b in
            switch (keys[a], keys[b]) {
            case (nil, nil): return a < b
            case (nil, _): return false
            case (_, nil): return true
            case let (x?, y?):
                let result = x.localizedStandardCompare(y)
                if result == .orderedSame { return a < b }
                return ascending ? result == .orderedAscending : result == .orderedDescending
            }
        }
    }
}

/// Where the arrow, Home, End and page keys move a DataTable's selection: never past either end, and nowhere in an empty table.
public enum DataTableKeys {
    public enum Move: Sendable { case up, down, first, last, pageUp, pageDown }

    /// Rows a page key moves.
    public static let page = 10

    /// The row `move` selects from row `from` (nil: none selected) in a table of `count` rows.
    public static func next(_ move: Move, from: Int?, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let last = count - 1
        switch move {
        case .down: return min((from ?? -1) + 1, last)
        case .up: return max((from ?? count) - 1, 0)
        case .first: return 0
        case .last: return last
        case .pageDown: return min((from ?? -1) + page, last)
        case .pageUp: return max((from ?? count) - page, 0)
        }
    }
}

/// komando's DataTable sizes.
enum DataTableMetric {
    static let header = G.Height.tableHeader
    static func row(dense: Bool) -> CGFloat { dense ? G.Height.control28 : G.Height.row32 }
    static let cellPadding = G.Space.s12
}

/// The desktop table (komando's DataTable card): a 28 header on the panel, rows of 32 (28 `dense`) with a soft hairline between them,
/// built lazily so a table of thousands scrolls. A click selects, a double click or Return opens, ↑ ↓ Home End Page Up Page Down move
/// the selection and scroll to it. With `sort`, a click on a header sorts by it. The table takes keyboard focus as one stop and draws
/// a 2 pt copper line inside its edge while it has it. From `readoutFrom` rows (1,000) the system scroller gives way to a thumb
/// never shorter than 20 that drags, and `position` follows the rows in view for a `TableReadout` in the section head ("512–524 of
/// 1,000"); VoiceOver reads the same position as the scroll area's value. VoiceOver reads each header as a heading (with its sort state when it sorts)
/// and each row as one button with an Open action. It draws no card: the caller puts it in one (radius 12, a border), as komando does.
public struct DataTable<Item: Identifiable, Cells: View>: View {
    @Environment(\.accentTheme) private var accent
    public let columns: [DataTableColumn]
    public let items: [Item]
    @Binding public var selection: Item.ID?
    public var sort: Binding<DataTableSort?>?
    public var dense: Bool
    /// The rows in view, for a `TableReadout`; nil below `readoutFrom` rows.
    public var position: Binding<TablePosition?>?
    public var readoutFrom: Int
    public var onOpen: (Item) -> Void
    /// One view per column, in order.
    @ViewBuilder public var cells: (Item) -> Cells
    @FocusState private var focused: Bool

    public init(columns: [DataTableColumn], items: [Item], selection: Binding<Item.ID?>, sort: Binding<DataTableSort?>? = nil,
                dense: Bool = false, position: Binding<TablePosition?>? = nil, readoutFrom: Int = TablePosition.threshold,
                onOpen: @escaping (Item) -> Void = { _ in }, @ViewBuilder cells: @escaping (Item) -> Cells) {
        self.columns = columns
        self.items = items
        self._selection = selection
        self.sort = sort
        self.dense = dense
        self.position = position
        self.readoutFrom = readoutFrom
        self.onOpen = onOpen
        self.cells = cells
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(columns, id: \.title) { column in header(column) }
            }
            .textStyle(.small).foregroundStyle(G.text2)
            .frame(height: DataTableMetric.header)
            .background(G.panel)
            Rectangle().fill(G.border).frame(height: G.Line.hair)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { item in row(item) }
                    }
                }
                .tablePosition(rowHeight: DataTableMetric.row(dense: dense), total: items.count, threshold: readoutFrom, position: position)
                .focusable()
                .focusEffectDisabled()
                .focused($focused)
                .overlay {
                    if focused { Rectangle().strokeBorder(accent.edge, lineWidth: G.Line.strong).allowsHitTesting(false) }
                }
                .onKeyPress(keys: [.upArrow, .downArrow, .home, .end, .pageUp, .pageDown, .return]) { press in
                    guard press.modifiers.isDisjoint(with: [.command, .option, .control, .shift]) else { return .ignored }
                    return handle(press.key, proxy)
                }
            }
        }
    }

    private func row(_ item: Item) -> some View {
        let selected = selection == item.id
        return DataTableRow(selected: selected, last: item.id == items.last?.id, height: DataTableMetric.row(dense: dense)) {
            HStack(spacing: 0) {
                Group(subviews: cells(item)) { subviews in
                    ForEach(Array(subviews.enumerated()), id: \.offset) { i, view in
                        if i < columns.count { cell(view, columns[i]) }
                    }
                }
            }
        }
        .id(item.id)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { selection = item.id; focused = true }
        .accessibilityAction(named: GlamorText.string(.tableOpen)) { onOpen(item) }
        .onTapGesture(count: 2) { onOpen(item) }
        .simultaneousGesture(TapGesture().onEnded { selection = item.id; focused = true })
    }

    private func cell(_ content: some View, _ column: DataTableColumn) -> some View {
        content
            .lineLimit(1)
            .padding(.horizontal, DataTableMetric.cellPadding)
            .frame(width: column.width, alignment: column.alignment)
            .frame(maxWidth: column.width == nil ? .infinity : nil, alignment: column.alignment)
    }

    /// A header's name; with `sort`, a button the size of the whole header cell that sorts by it and shows the chevron when it does.
    @ViewBuilder private func header(_ column: DataTableColumn) -> some View {
        if let sort, column.sortable {
            let on = sort.wrappedValue?.column == column.title
            let up = sort.wrappedValue?.ascending ?? true
            Button {
                sort.wrappedValue = sort.wrappedValue?.toggled(column.title) ?? DataTableSort(column: column.title)
            } label: {
                cell(HStack(spacing: G.Space.labelIcon) {
                    Text(column.title)
                    if on {
                        Image(systemName: up ? "chevron.up" : "chevron.down")
                            .icon(G.Icon.xs, weight: .bold)
                            .accessibilityHidden(true)
                    }
                }, column)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            // Inside the header cell: the first and last cells meet the table's edge, where a card's clip cuts a ring outside.
            .plainFocusInsideButton()
            .accessibilityLabel(column.title)
            .accessibilityValue(on ? (up ? GlamorText.string(.tableSortedUp) : GlamorText.string(.tableSortedDown)) : "")
            .accessibilityHint(GlamorText.string(.tableSortHint, column.title))
            .accessibilityAddTraits(on ? [.isHeader, .isSelected] : .isHeader)
        } else {
            cell(Text(column.title).accessibilityAddTraits(.isHeader), column)
        }
    }

    private func handle(_ key: KeyEquivalent, _ proxy: ScrollViewProxy) -> KeyPress.Result {
        let at = items.firstIndex { $0.id == selection }
        let move: DataTableKeys.Move
        switch key {
        case .return:
            guard let at else { return .ignored }
            onOpen(items[at])
            return .handled
        case .upArrow: move = .up
        case .downArrow: move = .down
        case .home: move = .first
        case .end: move = .last
        case .pageUp: move = .pageUp
        case .pageDown: move = .pageDown
        default: return .ignored
        }
        guard let next = DataTableKeys.next(move, from: at, count: items.count) else { return .ignored }
        selection = items[next].id
        proxy.scrollTo(items[next].id)
        return .handled
    }
}

/// A row's ground: the selection tint with its marker, the card's hover, and the soft hairline under it.
private struct DataTableRow<Content: View>: View {
    @Environment(\.accentTheme) private var accent
    let selected: Bool
    let last: Bool
    let height: CGFloat
    @ViewBuilder var content: () -> Content
    @State private var hover = false

    var body: some View {
        content()
            .textStyle(.body).foregroundStyle(G.text)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
            .background(selected ? accent.subtle : (hover ? G.Hover.onCard : .clear))
            .selectedMarker(selected)
            .overlay(alignment: .bottom) {
                if !last { Rectangle().fill(G.border.opacity(G.Opacity.softHairline)).frame(height: G.Line.hair) }
            }
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}
#endif
