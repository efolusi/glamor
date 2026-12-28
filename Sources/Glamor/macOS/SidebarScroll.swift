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

/// Gives a row an identity of its own, feeds its focus to the ring its style draws (`FocusFed`), switches the system ring off, and asks the enclosing `SidebarScroll` to bring it into view when it gains keyboard focus.
/// Goes on the `Button` itself, outside its `ButtonStyle`, and reads focus with `@FocusState`: the `isFocused` environment value never
/// turned true for a button with a custom style (run 7 of v0.4.0 scrolled nothing; the probe in `SidebarFocusReadingTests` shows
/// the environment value stays false there and the focus state does not).
struct RevealWhenFocused: ViewModifier {
    @FocusState private var isFocused: Bool
    @Environment(\.revealRow) private var revealRow
    @State private var rowID = UUID()

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .environment(\.fedFocus, isFocused)
            .focusEffectDisabled()   // on the Button: macOS's own ring would draw beside Glamor's (glamor#194)
            .id(rowID)
            .onChange(of: isFocused) { _, focused in
                if focused { revealRow.reveal(rowID) }
            }
    }
}

extension View {
    /// The row scrolls into view of its `SidebarScroll` when keyboard focus reaches it.
    func revealWhenFocused() -> some View { modifier(RevealWhenFocused()) }
}
#endif
