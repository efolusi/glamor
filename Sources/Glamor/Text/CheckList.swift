import SwiftUI
#if os(macOS)
import AppKit
#endif

/// One check of a `CheckList`: its name in plain words, how it went, and for a check that needs attention what is wrong.
/// Its texts can come from a command, so they are cleaned (`DisplayText`): no escape code, control character or direction override is
/// shown, spoken or copied. The name and the key are one line; the detail and the message keep their line breaks.
public struct CheckItem: Identifiable, Sendable {
    public enum Status: Sendable, CaseIterable {
        case passed
        /// It failed, or it could not run.
        case needsAttention
    }

    /// Unique in the list. An open "Details for support" stays open while the item keeps its id, also after the checks run again.
    public let id: String
    public let name: String
    public let status: Status
    /// The check's own short name in the tool that ran it, shown in mono on a chip after the name.
    public let key: String?
    /// One plain line under the name: what is wrong, or a count for a group of checks.
    public let detail: String?
    /// The tool's own message and its fix, behind "Details for support".
    public let support: String?

    /// `id`: nil takes the key, or the name when there is no key.
    public init(name: String, status: Status, key: String? = nil, detail: String? = nil, support: String? = nil, id: String? = nil) {
        // An empty text is no text: no gap, no empty chip and no disclosure that opens nothing.
        func given(_ text: String?) -> String? { text.flatMap { $0.isEmpty ? nil : $0 } }
        self.name = DisplayText.line(name)
        self.status = status
        self.key = given(key.map(DisplayText.line))
        self.detail = given(detail.map(DisplayText.clean))
        self.support = given(support.map(DisplayText.clean))
        self.id = id ?? self.key ?? self.name
    }
}

/// The check list: the result of a tool's self-check, one row per check in the caller's order. Its title, when the checks ran and
/// how many failed are the caller's words around it (a `DetailPanel`'s title and subtitle, a line after the list).
///
/// - A row is a status icon, the name, the check's own name in mono on a chip (it moves under the name when they do not fit on one
///   line), and an optional line under them. Nothing is cut: every text wraps.
/// - Passed is a check in a circle (`G.ok`), needs attention an exclamation mark in a circle (`G.danger`). The shape differs, not only
///   the colour, and VoiceOver says "Passed" or "Needs attention" as the row's value.
/// - "Details for support" is a button (24 high at least on the Mac, 44 on iOS) that opens the tool's own message in place, in mono
///   on the sunken ground. VoiceOver names it with its check and says expanded or collapsed.
/// - The message is there to send on: it can be selected, VoiceOver has a "Copy" action on it, and on the Mac it is a Tab stop with
///   the focus ring where ⌘C copies all of it.
/// - No motion: a status is true on the first frame, and the message opens at once.
public struct CheckList: View {
    public let items: [CheckItem]
    /// True only for still pictures: every message starts open.
    private var startsOpen = false

    /// Between two rows: space-2.5 (10).
    public static let rowGap = CGFloat(GlamorTokens.Length.space25)
    /// The status icon's box.
    public static let iconSide = G.Icon.md
    /// Status icon to words: space-2.5 (10). The disclosure is a control, so its chevron keeps the controls' gap, `G.Space.labelIcon`.
    public static let iconGap = CGFloat(GlamorTokens.Length.space25)
    /// Name to chip on one line.
    public static let keyGap = G.Space.s8
    /// Between the lines of a row.
    public static let lineGap = G.Space.s4
    #if os(macOS)
    /// The disclosure's least height.
    public static let disclosureMinHeight = G.Height.control24
    #else
    /// The disclosure's least height: a touch target.
    public static let disclosureMinHeight = G.touch
    #endif

    public init(_ items: [CheckItem]) {
        self.items = items
    }

    /// The status colour of the icon.
    static func tone(_ status: CheckItem.Status) -> Color { status == .passed ? G.ok : G.danger }

    /// SF Symbol; the line set's icon of the same name on other platforms.
    static func symbol(_ status: CheckItem.Status) -> String {
        switch status {
        case .passed: "checkmark.circle"
        case .needsAttention: "exclamationmark.circle"
        }
    }

    /// What VoiceOver reads for a row: the name, the check's own name, then the line under them.
    static func spoken(_ item: CheckItem) -> String {
        let name = [item.name, item.key].compactMap { $0 }.joined(separator: ", ")
        return item.detail.map { name + ". " + $0 } ?? name
    }

    /// What VoiceOver says after it.
    static func spokenValue(_ status: CheckItem.Status, language: String? = nil) -> String {
        switch status {
        case .passed: GlamorText.string(.checkPassed, language: language)
        case .needsAttention: GlamorText.string(.checkAttention, language: language)
        }
    }

    /// The disclosure's VoiceOver name: its words, then its check, so two of them are told apart.
    static func disclosureName(_ item: CheckItem, language: String? = nil) -> String {
        GlamorText.string(.checkSupport, language: language) + ": " + item.name
    }

    /// The disclosure's chevron: right when closed, down when open.
    static func chevron(isOpen: Bool) -> String {
        switch isOpen {
        case true: "chevron.down"
        case false: "chevron.right"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) {
            ForEach(items) { CheckRow(item: $0, isOpen: startsOpen) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// The same list with every message open, for still pictures.
    func opened() -> Self { var copy = self; copy.startsOpen = true; return copy }
}

/// One row of a CheckList. It holds whether its message is open.
private struct CheckRow: View {
    let item: CheckItem
    @State private var isOpen: Bool
    #if os(iOS)
    @ScaledMetric(relativeTo: .subheadline) private var scaledIconSide: CGFloat = CheckList.iconSide
    #endif

    init(item: CheckItem, isOpen: Bool) {
        self.item = item
        self._isOpen = State(initialValue: isOpen)
    }

    var body: some View {
        HStack(alignment: .top, spacing: CheckList.iconGap) {
            icon
            VStack(alignment: .leading, spacing: CheckList.lineGap) {
                words
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(CheckList.spoken(item))
                    .accessibilityValue(CheckList.spokenValue(item.status))
                    .accessibilityAddTraits(.isStaticText)
                if let support = item.support {
                    disclosure
                    if isOpen { message(support) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: CheckList.lineGap) {
            if let key = item.key {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: CheckList.keyGap) { name; chip(key) }
                    VStack(alignment: .leading, spacing: CheckList.lineGap) { name; chip(key) }
                }
            } else {
                name
            }
            if let detail = item.detail { line(detail) }
        }
    }

    #if os(macOS)
    private var icon: some View {
        Image(systemName: CheckList.symbol(item.status)).icon(CheckList.iconSide, weight: .medium)
            .foregroundStyle(CheckList.tone(item.status))
    }

    private var name: some View {
        Text(item.name).textStyle(.body).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
    }

    private func chip(_ key: String) -> some View {
        Text(key).textStyle(.monoS).foregroundStyle(G.text3).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, G.Space.s4)
            .background(G.subtle, in: RoundedRectangle(cornerRadius: G.Radius.r4, style: .continuous))
    }

    private func line(_ detail: String) -> some View {
        Text(detail).textStyle(.caption).foregroundStyle(G.text2).fixedSize(horizontal: false, vertical: true)
    }

    private var disclosure: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: G.Space.labelIcon) {
                Image(systemName: CheckList.chevron(isOpen: isOpen)).icon(G.Icon.sm, weight: .semibold)
                Text(GlamorText.string(.checkSupport)).textStyle(.caption.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(G.text2)
            .frame(minHeight: CheckList.disclosureMinHeight)
            .contentShape(Rectangle())
        }
        .plainFocusButton(G.Radius.r4)
        .accessibilityLabel(CheckList.disclosureName(item))
        .accessibilityValue(GlamorText.string(isOpen ? .sidebarExpanded : .sidebarCollapsed))
    }

    private func message(_ support: String) -> some View {
        Text(support).textStyle(.mono).modifier(SupportText(text: support))
    }
    #else
    private var icon: some View {
        Image(systemName: CheckList.symbol(item.status)).font(G.body.weight(.medium))
            .frame(width: scaledIconSide, height: scaledIconSide)
            .foregroundStyle(CheckList.tone(item.status))
            // Centred on the name's first line (15 point text on a line of about 20).
            .padding(.top, G.Space.s2)
            .accessibilityHidden(true)
    }

    private var name: some View {
        Text(item.name).font(G.body).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
    }

    private func chip(_ key: String) -> some View {
        Text(key).font(G.monoTiny).foregroundStyle(G.text3).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, G.Space.s4)
            .background(G.subtle, in: RoundedRectangle(cornerRadius: G.Radius.r4, style: .continuous))
    }

    private func line(_ detail: String) -> some View {
        Text(detail).font(G.caption).foregroundStyle(G.text2).fixedSize(horizontal: false, vertical: true)
    }

    private var disclosure: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: G.Space.labelIcon) {
                Image(systemName: CheckList.chevron(isOpen: isOpen)).font(G.caption.weight(.semibold)).accessibilityHidden(true)
                Text(GlamorText.string(.checkSupport)).font(G.caption.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(G.text2)
            .frame(minHeight: CheckList.disclosureMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CheckList.disclosureName(item))
        .accessibilityValue(GlamorText.string(isOpen ? .sidebarExpanded : .sidebarCollapsed))
    }

    private func message(_ support: String) -> some View {
        Text(support).font(G.monoSmall).modifier(SupportText(text: support))
    }
    #endif
}

/// The opened message: wraps, can be selected, on the sunken ground; one VoiceOver element with a "Copy" action. On the Mac Tab
/// reaches it (with Keyboard navigation on, as for a button) and ⌘C copies the whole of it.
struct SupportText: ViewModifier {
    let text: String
    #if os(macOS)
    @FocusState private var isFocused: Bool
    #endif

    func body(content: Content) -> some View {
        box(content)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityAction(named: GlamorText.string(.copy)) { Self.copy(text) }
    }

    private func words(_ content: Content) -> some View {
        content
            .foregroundStyle(G.text2)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .padding(G.Space.s8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(G.subtle, in: RoundedRectangle(cornerRadius: G.Radius.r8, style: .continuous))
    }

    #if os(macOS)
    private func box(_ content: Content) -> some View {
        words(content)
            .focusRing(G.Radius.r8, isFocused: isFocused)
            .focusable(interactions: .activate)
            .focusEffectDisabled()
            .focused($isFocused)
            .onCopyCommand { [NSItemProvider(object: text as NSString)] }
    }

    /// Puts the whole message on the pasteboard and says "Copied". A test gives a pasteboard of its own.
    static func copy(_ text: String, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        AccessibilityNotification.Announcement(GlamorText.string(.copied)).post()
    }
    #else
    private func box(_ content: Content) -> some View { words(content) }

    static func copy(_ text: String) { copyAndSay(text) }
    #endif
}
