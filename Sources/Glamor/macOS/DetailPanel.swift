#if os(macOS)
import AppKit
import SwiftUI

/// DetailPanel: the right-hand panel that shows one selected item (an inspector). A head with a title and an optional
/// quiet line under it ("Today, 10:42"), then the caller's content in a column: `DetailFields`, `DetailCopyField`,
/// `DetailDivider` and its actions at the end. On iOS the same type is a pushed page (DetailPanel+iOS.swift).
///
/// - 340 wide (`G.Width.inspector`), as tall as its parent, on the panel ground with a hairline on its leading edge.
///   The content scrolls when it is taller than the window.
/// - One VoiceOver container named by its title; the title is a heading, so the rotor jumps to it.
/// - No motion of its own: the caller swaps its content when the selection changes.
public struct DetailPanel<Content: View>: View {
    public let title: String
    public let subtitle: String?
    private let content: Content
    /// False only for still pictures: ImageRenderer draws nothing inside a ScrollView.
    var scrolls = true

    public static var width: CGFloat { G.Width.inspector }
    /// Around the content, and between the head and each part of the content.
    public static var padding: CGFloat { G.Space.s20 }
    public static var gap: CGFloat { G.Space.s20 }
    /// Title to the quiet line under it.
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
                    Text(title).textStyle(.titleS).foregroundStyle(G.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).textStyle(.caption).foregroundStyle(G.text3)
                    }
                }
                content
            }
            .padding(Self.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .textStyle(.body)
        .foregroundStyle(G.text)
        .frame(width: Self.width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(G.panel)
        .overlay(alignment: .leading) { Rectangle().fill(G.border).frame(width: G.Line.hair) }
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
    /// Between two fields: space-2.5 (10), the approved panel's row gap.
    public static var rowGap: CGFloat { CGFloat(GlamorTokens.Length.space25) }

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One row of a DetailFields list: a muted label in a column of 84 and its value beside it. The value wraps (never
/// truncates) and can be selected. Label and value are one VoiceOver element, "Account, 1001".
public struct DetailField<Value: View>: View {
    public let label: String
    /// What VoiceOver says for the value: the value view can be any view, so the caller says it in words.
    public let spoken: String
    private let value: Value

    /// The label column.
    public static var labelWidth: CGFloat { G.Width.detailLabel }
    /// Label column to value.
    public static var columnGap: CGFloat { G.Space.s12 }

    public init(_ label: String, spoken: String, @ViewBuilder value: () -> Value) {
        self.label = label
        self.spoken = spoken
        self.value = value()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.columnGap) {
            Text(label).foregroundStyle(G.text3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: Self.labelWidth, alignment: .leading)
            value
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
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

/// A field for a long code people copy (a hash, an id): the value in mono on one line, cut in the middle so both ends
/// stay readable, whole in its tooltip, and a Copy button after it. The button is its own Tab stop, named
/// "Copy <label>"; the label and value are one element before it.
public struct DetailCopyField: View {
    public let label: String
    public let value: String

    public init(_ label: String, value: String) {
        self.label = label
        self.value = value
    }

    /// What VoiceOver calls the Copy button.
    static func copyName(_ label: String, language: String? = nil) -> String {
        GlamorText.string(.copy, language: language) + " " + label
    }

    public var body: some View {
        HStack(alignment: .center, spacing: G.Space.labelIcon) {
            HStack(alignment: .firstTextBaseline, spacing: DetailField<Text>.columnGap) {
                Text(label).foregroundStyle(G.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: DetailField<Text>.labelWidth, alignment: .leading)
                Text(value).textStyle(.mono).lineLimit(1).truncationMode(.middle)
                    .help(value)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label + ", " + value)
            CopyButton(text: value, help: Self.copyName(label))
        }
    }
}

/// The hairline between two groups of a DetailPanel.
public struct DetailDivider: View {
    public init() {}
    public var body: some View {
        Rectangle().fill(G.border).frame(height: G.Line.hair).accessibilityHidden(true)
    }
}
#endif
