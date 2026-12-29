import SwiftUI

/// The position readout for a section head: "512–524 of 1,000" in small secondary text with even digits, read by VoiceOver as
/// "Rows 512 to 524 of 1,000". Draws nothing before the table has a position.
public struct TableReadout: View {
    public let position: TablePosition?

    public init(_ position: TablePosition?) {
        self.position = position
    }

    public var body: some View {
        if let position {
            Text(verbatim: position.text())
                #if os(macOS)
                .textStyle(.small)
                #else
                .font(G.small)
                #endif
                .monospacedDigit()
                .foregroundStyle(G.text2)
                .lineLimit(1)
                .accessibilityLabel(position.spoken())
                .accessibilityAddTraits(.updatesFrequently)
        }
    }
}

extension View {
    /// A scroll view of rows `rowHeight` tall, `total` of them: from `threshold` rows on, the system indicator gives way to a
    /// thumb never shorter than 20 that can be dragged, `position` follows the rows in view, and VoiceOver reads the position
    /// as the scroll area's value. Below `threshold` the scroll view is left as it is and `position` is nil.
    /// Apply it to the `ScrollView` itself.
    public func tablePosition(rowHeight: CGFloat, total: Int, threshold: Int = TablePosition.threshold,
                              position: Binding<TablePosition?>? = nil) -> some View {
        modifier(TablePositionScroll(rowHeight: rowHeight, total: total, on: TablePosition.shows(total: total, from: threshold),
                                     position: position))
    }
}

/// What `tablePosition` reads from the scroll view.
struct ScrollReading: Equatable {
    var offset: CGFloat = 0
    var viewport: CGFloat = 0
    var content: CGFloat = 0
}

struct TablePositionScroll: ViewModifier {
    let rowHeight: CGFloat
    let total: Int
    let on: Bool
    let position: Binding<TablePosition?>?
    @State private var scroll = ScrollPosition()
    @State private var reading = ScrollReading()

    private var current: TablePosition? {
        TablePosition(offset: reading.offset, viewport: reading.viewport, rowHeight: rowHeight, total: total)
    }

    func body(content: Content) -> some View {
        if on {
            content
                .scrollIndicators(.hidden)
                .scrollPosition($scroll)
                .onScrollGeometryChange(for: ScrollReading.self) { g in
                    ScrollReading(offset: g.contentOffset.y + g.contentInsets.top, viewport: g.containerSize.height,
                                  content: g.contentSize.height)
                } action: { _, new in
                    reading = new
                    position?.wrappedValue = current
                }
                .onChange(of: total) { position?.wrappedValue = current }
                .accessibilityValue(current?.spoken() ?? "")
                .overlay(alignment: .topTrailing) {
                    ScrollThumb(geometry: ScrollThumbGeometry(offset: reading.offset, viewport: reading.viewport,
                                                              content: reading.content, track: reading.viewport)) { y in
                        scroll.scrollTo(y: y)
                    }
                }
                .onDisappear { position?.wrappedValue = nil }
        } else {
            content.onAppear { position?.wrappedValue = nil }
        }
    }
}

/// The thumb `tablePosition` draws: a capsule in `text3` (4.5:1 or more on every surface, `ContrastTests`; darker with Increase
/// contrast), in a strip wide enough to grab. Dragging it scrolls; VoiceOver skips it, the scroll area reads the position.
struct ScrollThumb: View {
    let geometry: ScrollThumbGeometry
    let scrollTo: (CGFloat) -> Void
    @State private var dragStart: CGFloat?

    var body: some View {
        Capsule()
            .fill(G.text3)
            .frame(width: G.Space.s4, height: geometry.length)
            .frame(width: G.Space.s12, height: geometry.length)
            .contentShape(Rectangle())
            .offset(y: geometry.y)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let start = dragStart ?? geometry.y
                        dragStart = start
                        scrollTo(geometry.offset(forThumbY: start + drag.translation.height))
                    }
                    .onEnded { _ in dragStart = nil }
            )
            .accessibilityHidden(true)
    }
}
