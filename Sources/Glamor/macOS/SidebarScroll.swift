#if os(macOS)
import SwiftUI

/// The scrolling list of a sidebar: a plain stack in a `ScrollView` that scrolls the row that takes keyboard focus into view.
/// A plain stack, not a lazy one, so every row is in the accessibility tree and the Tab order. SwiftUI does not scroll a row that
/// Tab focuses into view by itself: run 6 of v0.4.0 tabbed to the last row of `sidebar-a` and it sat at y 978 in a window that
/// ends at 756, focused and not visible (WCAG 2.4.7, and 2.4.11: focus not obscured). Each row (`SidebarItemStyle`) tells this
/// list through the environment when it gains focus, and the list scrolls to it by the minimum distance.
struct SidebarScroll<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: G.Row.gap) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(G.Row.listInset)
            }
            .environment(\.revealRow, RevealRow { proxy.scrollTo($0) })
        }
    }
}

/// What a row calls when it takes keyboard focus. The default does nothing: a row outside a `SidebarScroll` (the pinned footer)
/// has nothing to scroll.
struct RevealRow {
    let reveal: (UUID) -> Void
    init(_ reveal: @escaping (UUID) -> Void = { _ in }) { self.reveal = reveal }
}

private struct RevealRowKey: EnvironmentKey {
    static let defaultValue = RevealRow()
}

extension EnvironmentValues {
    var revealRow: RevealRow {
        get { self[RevealRowKey.self] }
        set { self[RevealRowKey.self] = newValue }
    }
}

/// Gives a row an identity of its own and asks the enclosing `SidebarScroll` to bring it into view when it gains keyboard focus.
struct RevealWhenFocused: ViewModifier {
    @Environment(\.isFocused) private var isFocused
    @Environment(\.revealRow) private var revealRow
    @State private var rowID = UUID()

    func body(content: Content) -> some View {
        content
            .id(rowID)
            .onChange(of: isFocused) { _, focused in
                if focused { revealRow.reveal(rowID) }
            }
    }
}
#endif
