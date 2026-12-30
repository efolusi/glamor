#if os(macOS)
import SwiftUI

/// One place in the sidebar: a symbol, its name and, when the caller gives one, a count. The chosen row is drawn by
/// `SidebarItemStyle`. VoiceOver reads one name (the title), the count's spoken words as its value and the
/// selected trait; the symbol and the count's pill are not read a second time. A `help` is the row's tooltip. Without
/// one the name is the tooltip of the (clipped) text alone: on macOS a tooltip is the row's AXHelp, so the name as the
/// row's tooltip would be read a second time.
public struct SidebarItem: View {
    @Environment(\.accentTheme) private var accent
    let title: String
    let symbol: String
    let isSelected: Bool
    let count: SidebarCount?
    let isSoon: Bool
    let help: String?
    let action: () -> Void

    /// `isSoon`: the place is not built yet; the word "Soon" takes the place of the count, so a `count` given with it is
    /// not drawn and not read.
    public init(_ title: String, symbol: String, isSelected: Bool,
                count: SidebarCount? = nil, isSoon: Bool = false, help: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.isSelected = isSelected
        self.count = count
        self.isSoon = isSoon
        self.help = help
        self.action = action
    }

    /// A row for a place of the registry: selected while `selection` holds its id, and pressing it selects it.
    public init(place: Place, selection: Binding<Place.ID>, count: SidebarCount? = nil, isSoon: Bool = false) {
        self.init(place.title, symbol: place.symbol, isSelected: selection.wrappedValue == place.id, count: count, isSoon: isSoon) {
            selection.wrappedValue = place.id
        }
    }

    /// What VoiceOver reads after the name: "Soon, not available yet" for a place not built yet, else the count's words,
    /// or nothing.
    var spokenValue: String { isSoon ? GlamorText.string(.markSoonSpoken) : count?.spoken ?? "" }

    /// The name's and the symbol's colour: `text` when chosen, `text2` otherwise, and always `text2` for a place not
    /// built yet (the fill and the marker still say it is chosen).
    var titleInk: Color { isSelected && !isSoon ? G.text : G.text2 }

    /// The caller's extra words, as the row's tooltip (and so its help text for VoiceOver); nil when there are none.
    var rowHelp: String? { help }

    /// The name as a hover tooltip on the text, only when the caller gave no `help` (a narrow sidebar clips long names).
    /// The text is hidden from VoiceOver, which reads the row's own label.
    var nameTooltip: String? { help == nil ? title : nil }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: G.Space.labelIcon) {
                Image(systemName: symbol).icon(G.Icon.md)
                nameText
                Spacer(minLength: G.Space.s8)
                if isSoon { soonWord } else if let count { countPill(count) }
            }
            .foregroundStyle(titleInk)
        }
        .buttonStyle(SidebarItemStyle(isSelected: isSelected))
        .revealWhenFocused()
        .help(ifPresent: rowHelp)
        .accessibilityLabel(title)
        .accessibilityValue(spokenValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var nameText: some View {
        Text(title).textStyle(.body).lineLimit(1)
            .help(ifPresent: nameTooltip)
            .accessibilityHidden(true)
    }

    /// The plain word "Soon" in `text2`, no pill and no fill: the place is quiet, not a status. Spoken through the
    /// row's value, so hidden here.
    private var soonWord: some View {
        Text(GlamorText.string(.markSoon)).textStyle(.caption).foregroundStyle(G.text2).lineLimit(1).fixedSize()
            .accessibilityHidden(true)
    }

    /// `accentFg` on `accentSubtle`, never `accent` as text (copper is 2.72:1 on a card); tabular so a count that
    /// changes does not move the name. Spoken through the row's value, so hidden here.
    private func countPill(_ count: SidebarCount) -> some View {
        Text(count.value, format: .number)
            .textStyle(.small).monospacedDigit()
            .foregroundStyle(accent.subtleFg)
            .padding(.horizontal, G.Space.s8)
            .frame(height: G.Height.pill)
            .background(accent.subtle, in: Capsule())
            .accessibilityHidden(true)
    }
}
#endif
