import SwiftUI

/// The explain box: a quiet box under a headline that answers one "what does this mean" question ("Address check,
/// nothing sent"), with an optional link to go further ("See the real connection").
///
/// - The sunken ground (`G.subtle`), radius 8, 10 by 12 inside; an icon in the accent's brown (3:1 or more as a shape),
///   the title semibold, the answer `caption` in `text2`, the link in the link colour with a chevron.
/// - Put it only where a state needs an answer; a normal row has none.
/// - The title and the answer are one VoiceOver element, "Address check, nothing sent. Before connecting…"; the link
///   is its own button and Tab stop, at least 24 high on the Mac and 44 on iOS. No motion.
public struct ExplainBox: View {
    @Environment(\.accentTheme) private var accent
    /// An SF Symbol name; the line set's icon of the same name on other platforms.
    public let symbol: String
    public let title: String
    public let text: String
    public let link: String?
    private let action: (() -> Void)?

    static let ground = G.subtle
    public static let radius = G.Radius.r8
    public static let verticalPadding = CGFloat(GlamorTokens.Length.space25)
    public static let horizontalPadding = G.Space.s12
    /// The icon's box.
    public static let iconSide = G.Icon.md
    /// Icon to words, and word to the link's chevron.
    public static let iconGap = G.Space.labelIcon
    #if os(macOS)
    /// The link's least height.
    public static let linkMinHeight = G.Height.control24
    #else
    /// The link's least height: a touch target.
    public static let linkMinHeight = G.touch
    @ScaledMetric(relativeTo: .subheadline) private var scaledIconSide: CGFloat = ExplainBox.iconSide
    #endif

    /// A box with no link.
    public init(symbol: String, title: String, text: String) {
        self.symbol = symbol
        self.title = title
        self.text = text
        self.link = nil
        self.action = nil
    }

    /// A box with a link after the answer.
    public init(symbol: String, title: String, text: String, link: String, action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.text = text
        self.link = link
        self.action = action
    }

    /// What VoiceOver reads for the words: the title, then the answer.
    static func spoken(title: String, text: String) -> String {
        title + ". " + text
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Self.iconGap) {
            icon
            VStack(alignment: .leading, spacing: G.Space.s2) {
                words
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.spoken(title: title, text: text))
                    .accessibilityAddTraits(.isStaticText)
                if let link, let action { linkButton(link, action: action).fixedSize(horizontal: false, vertical: true) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, Self.verticalPadding)
        .padding(.horizontal, Self.horizontalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Self.ground, in: RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    #if os(macOS)
    private var icon: some View {
        Image(systemName: symbol).icon(Self.iconSide, weight: .medium).foregroundStyle(accent.subtleFg)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: G.Space.s2) {
            Text(title).textStyle(.bodyStrong).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
            Text(text).textStyle(.caption).foregroundStyle(G.text2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func linkButton(_ link: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Self.iconGap) {
                Text(link).textStyle(.caption.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right").icon(G.Icon.sm, weight: .semibold)
            }
            .foregroundStyle(G.link)
            .frame(minHeight: Self.linkMinHeight)
            .contentShape(Rectangle())
        }
        .plainFocusButton(G.Radius.r4)
    }
    #else
    private var icon: some View {
        Image(systemName: symbol).font(G.body.weight(.medium))
            .frame(width: scaledIconSide, height: scaledIconSide)
            .foregroundStyle(accent.subtleFg)
            // Centred on the title's first line (15 point text on a line of about 20).
            .padding(.top, G.Space.s2)
            .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: G.Space.s2) {
            Text(title).font(G.bodyStrong).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
            Text(text).font(G.caption).foregroundStyle(G.text2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func linkButton(_ link: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Self.iconGap) {
                Text(link).font(G.caption.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right").font(G.caption.weight(.semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(G.link)
            .frame(minHeight: Self.linkMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    #endif
}
