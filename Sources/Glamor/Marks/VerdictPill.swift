import SwiftUI

/// A connection's verdict (GL143): an icon and a word, Allowed or Denied, in its status colour on an opaque capsule, and an
/// optional quiet caption beside it that says why ("rule 1", "no rule"). The caption is the caller's words.
///
/// - The word never truncates. On the Mac the caption truncates at its tail on one line and shows whole in the tooltip; on
///   iOS it never truncates: it wraps, and at the accessibility text sizes it moves under the pill.
/// - Pill and caption are one VoiceOver element, "Denied, rule 1"; the icon is hidden. It is never its own Tab stop: in a
///   table the row is the stop, and this phrase is part of the row's label.
/// - The ground is the status colour at `G.Opacity.pill` over `G.card`, opaque, so a hovered or selected row (in any accent
///   theme) never changes the word's contrast. No motion: a verdict is seen hundreds of times a day.
public struct VerdictPill: View {
    public enum Verdict: Sendable, CaseIterable {
        case allowed, denied
    }

    public let verdict: Verdict
    /// Why it was decided, in the caller's words. Nil or empty: the pill alone, with no gap left behind.
    public let caption: String?

    /// The icon's box.
    public static let iconSide = G.Icon.sm
    /// Icon to word. A mark is not a control, so the `labelIcon` gap (controls only) does not apply.
    public static let iconGap = G.Space.s4
    /// Padding on the icon side and on the word side.
    public static let leadingPadding = G.Space.pillIconSide
    public static let trailingPadding = G.Space.s8
    /// Pill to caption.
    public static let captionGap = G.Space.s8
    #if os(macOS)
    /// The pill's least height; it grows with the text.
    public static let minHeight = G.Height.pill
    #else
    /// The pill's padding above and below the word; no fixed height, so it grows with Dynamic Type.
    public static let verticalPadding = G.Space.s4
    /// Between the pill and the caption when the caption moves under it (accessibility text sizes).
    public static let stackGap = G.Space.s4
    #endif

    @Environment(\.colorSchemeContrast) private var contrast
    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var scaledIconGap: CGFloat = VerdictPill.iconGap
    @ScaledMetric(relativeTo: .caption2) private var scaledIconSide: CGFloat = VerdictPill.iconSide
    #endif

    public init(_ verdict: Verdict, caption: String? = nil) {
        self.verdict = verdict
        self.caption = caption
    }

    /// The status colour of the word and icon.
    static func tone(_ verdict: Verdict) -> Color { verdict == .allowed ? G.ok : G.danger }
    /// SF Symbol; the line set's `checkCircle` and `ban` on other platforms (GL148). The shape differs, not only the colour.
    static func symbol(_ verdict: Verdict) -> String {
        switch verdict {
        case .allowed: "checkmark.circle"
        case .denied: "nosign"
        }
    }

    static func word(_ verdict: Verdict, language: String? = nil) -> String {
        switch verdict {
        case .allowed: GlamorText.string(.verdictAllowed, language: language)
        case .denied: GlamorText.string(.verdictDenied, language: language)
        }
    }

    /// What VoiceOver says: the word, then the caption after a comma for the pause.
    static func spoken(_ verdict: Verdict, caption: String?, language: String? = nil) -> String {
        let word = word(verdict, language: language)
        guard let caption, !caption.isEmpty else { return word }
        return word + ", " + caption
    }

    private var shownCaption: String? { caption.flatMap { $0.isEmpty ? nil : $0 } }

    public var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.spoken(verdict, caption: caption))
    }

    #if os(macOS)
    @ViewBuilder private var content: some View {
        HStack(spacing: Self.captionGap) {
            pill
            if let text = shownCaption {
                Text(text).textStyle(.caption).foregroundStyle(G.text3)
                    .lineLimit(1).truncationMode(.tail)
                    .help(text)
            }
        }
    }

    private var pill: some View {
        HStack(spacing: Self.iconGap) {
            Image(systemName: Self.symbol(verdict)).icon(Self.iconSide)
            Text(Self.word(verdict)).textStyle(.small).lineLimit(1)
        }
        .foregroundStyle(Self.tone(verdict))
        .padding(.leading, Self.leadingPadding).padding(.trailing, Self.trailingPadding)
        .frame(minHeight: Self.minHeight)
        .background(Self.tone(verdict).opacity(G.Opacity.pill(contrast)), in: Capsule())
        .background(G.card, in: Capsule())
        .fixedSize()
    }
    #else
    @ViewBuilder private var content: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Self.stackGap))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Self.captionGap))
        layout {
            pill
            if let text = shownCaption {
                Text(text).font(G.caption).foregroundStyle(G.text3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var pill: some View {
        HStack(spacing: scaledIconGap) {
            Image(systemName: Self.symbol(verdict)).font(G.tiny)
                .frame(width: scaledIconSide, height: scaledIconSide)
                .accessibilityHidden(true)
            Text(DisplayText.line(Self.word(verdict))).font(G.tiny.weight(.medium)).lineLimit(1)
        }
        .foregroundStyle(Self.tone(verdict))
        .padding(.leading, Self.leadingPadding).padding(.trailing, Self.trailingPadding)
        .padding(.vertical, Self.verticalPadding)
        .background(Self.tone(verdict).opacity(G.Opacity.pill(contrast)), in: Capsule())
        .background(G.card, in: Capsule())
        .fixedSize()
    }
    #endif
}
