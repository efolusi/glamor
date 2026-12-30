#if os(iOS)
import SwiftUI
import UIKit

/// DetailPanel on iOS: the Mac's right-hand panel becomes a page the caller pushes (in a NavigationStack). The same
/// parts: a head with a title and an optional quiet line, then the caller's content in a column. The navigation bar
/// stays the caller's (its back button); the title is in the page, as a heading.
///
/// - The page scrolls, on the window ground, 16 from the screen's edges; text grows with Dynamic Type.
/// - A field puts its label above its value (a phone has no room for a label column).
public struct DetailPanel<Content: View>: View {
    public let title: String
    public let subtitle: String?
    private let content: Content
    /// False only for still pictures: ImageRenderer draws nothing inside a ScrollView.
    var scrolls = true

    /// From the screen's edges.
    public static var padding: CGFloat { G.Space.s16 }
    /// Between the head and each part of the content.
    public static var gap: CGFloat { G.Space.s16 }
    public static var subtitleGap: CGFloat { G.Space.s2 }

    public init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    public var body: some View {
        scroller {
            VStack(alignment: .leading, spacing: Self.gap) {
                VStack(alignment: .leading, spacing: Self.subtitleGap) {
                    Text(title).font(G.title).foregroundStyle(G.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).font(G.caption).foregroundStyle(G.text3)
                    }
                }
                content
            }
            .padding(Self.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(G.body)
        .foregroundStyle(G.text)
        .background(G.window)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    @ViewBuilder private func scroller<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        if scrolls { ScrollView { v() } } else { v().frame(maxHeight: .infinity, alignment: .top) }
    }

    /// The same panel without its scroll view, for still pictures.
    func still() -> Self { var copy = self; copy.scrolls = false; return copy }
}

/// The key-value list of a DetailPanel: one `DetailField` under the other.
public struct DetailFields<Content: View>: View {
    private let content: Content
    /// Between two fields: space-2.5 (10), as on the Mac.
    public static var rowGap: CGFloat { CGFloat(GlamorTokens.Length.space25) }

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One field: a muted label with its value under it. The value wraps (never truncates) and can be selected. Label and
/// value are one VoiceOver element, "Account, 1001".
public struct DetailField<Value: View>: View {
    public let label: String
    /// What VoiceOver says for the value: the value view can be any view, so the caller says it in words.
    public let spoken: String
    private let value: Value

    /// Label to value.
    public static var stackGap: CGFloat { G.Space.s2 }

    public init(_ label: String, spoken: String, @ViewBuilder value: () -> Value) {
        self.label = label
        self.spoken = spoken
        self.value = value()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.stackGap) {
            Text(label).font(G.caption).foregroundStyle(G.text3)
                .fixedSize(horizontal: false, vertical: true)
            value
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label + ", " + spoken)
    }
}

public extension DetailField where Value == Text {
    /// A field whose value is plain text.
    init(_ label: String, text: String) {
        self.init(label, spoken: text) { Text(text) }
    }
}

/// A field for a long code people copy (a hash, an id): the value in mono, wrapping, so a phone shows all of it, and a
/// Copy button of 44 after it. The button says "Copied" (VoiceOver and the success haptic) and is named "Copy <label>".
public struct DetailCopyField: View {
    public let label: String
    public let value: String
    @State private var copied = false

    public init(_ label: String, value: String) {
        self.label = label
        self.value = value
    }

    /// The value with a zero-width space between characters, so it wraps at any character and never hyphenates.
    static func breakable(_ value: String) -> String { value.map(String.init).joined(separator: "\u{200B}") }

    static func copyName(_ label: String, language: String? = nil) -> String {
        GlamorText.string(.copy, language: language) + " " + label
    }

    public var body: some View {
        HStack(alignment: .center, spacing: G.Space.labelIcon) {
            VStack(alignment: .leading, spacing: DetailField<Text>.stackGap) {
                Text(label).font(G.caption).foregroundStyle(G.text3)
                // A zero-width space after each character lets the code break anywhere without the hyphens Text
                // would add, which would read as part of the code. The Copy button copies `value` as it is.
                Text(Self.breakable(value)).font(G.mono)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label + ", " + value)
            Button {
                UIPasteboard.general.string = value
                announceCopied($copied)
            } label: {
                Image(systemName: copied ? "checkmark" : "square.on.square")
                    .font(G.body)
                    .foregroundStyle(copied ? G.ok : G.text2)
                    .frame(width: G.touch, height: G.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(copied ? GlamorText.string(.copied) : Self.copyName(label))
        }
    }
}

/// The hairline between two groups of a DetailPanel.
public struct DetailDivider: View {
    public init() {}
    public var body: some View {
        Rectangle().fill(G.border).frame(height: 1).accessibilityHidden(true)
    }
}
#endif
