import SwiftUI

/// A fold: a row that stands for itself and identical neighbours shows "×N" with a chevron, and opens in place to show
/// each. The chip is a mark, not a control: the row that holds it is the Tab stop and the button, and says whether it
/// is open. Its phrase, "8 like this, open to see each", goes into the row's label (`FoldChip.spoken`).
///
/// - Neutral: `G.text2` on the opaque `G.subtle` capsule, so a hovered or selected row (in any accent theme) never
///   changes the count's contrast. The chevron points down when folded and up when open; the shape changes, not a colour.
/// - A count under 2 draws nothing: one row is not a fold. The count is grouped for the language ("×1,000", "×1.000").
/// - No motion: the chevron swaps, it does not turn. A fold is seen many times on one screen.
public struct FoldChip: View {
    /// How many rows the fold stands for, itself included.
    public let count: Int
    /// Whether the fold is open (its rows shown below it).
    public let isOpen: Bool

    /// The chevron's box.
    public static let iconSide = G.Icon.sm
    /// Chevron to count: the marks' gap.
    public static let iconGap = G.Space.markIcon
    /// Padding on the chevron side and on the count side, as the verdict pill's.
    public static let leadingPadding = G.Space.pillIconSide
    public static let trailingPadding = G.Space.s8
    #if os(macOS)
    /// The chip's least height; it grows with the text.
    public static let minHeight = G.Height.pill
    #else
    /// Padding above and below the count; no fixed height, so it grows with Dynamic Type.
    public static let verticalPadding = G.Space.s2
    #endif

    #if os(iOS)
    @ScaledMetric(relativeTo: .caption2) private var markScale: CGFloat = 1
    @ScaledMetric(relativeTo: .caption2) private var scaledIconSide: CGFloat = FoldChip.iconSide
    #endif

    public init(count: Int, isOpen: Bool = false) {
        self.count = count
        self.isOpen = isOpen
    }

    /// Whether anything is drawn: a fold needs two rows or more.
    static func shows(_ count: Int) -> Bool { count >= 2 }

    /// SF Symbol; the line set's `chevronDown` and `chevronUp` on other platforms.
    static func symbol(isOpen: Bool) -> String {
        switch isOpen {
        case true: "chevron.up"
        case false: "chevron.down"
        }
    }

    /// The count's colour and the capsule's ground (`textSecondary` on `surfaceSunken`, the pairs the tests measure).
    static let ink = G.text2
    static let ground = G.subtle

    /// The count as drawn: "×8", grouped for the text's language (nil: the host app's, then the person's), not the
    /// region, so English text shows "×1,000" in any region, as the table position does.
    static func shown(_ count: Int, language: String? = nil) -> String {
        "×" + count.formatted(.number.locale(Locale(identifier: GlamorText.code(language))))
    }

    /// What VoiceOver says, for the chip and for the row that holds it: "8 like this, open to see each", and when open
    /// "8 like this, shown below".
    public static func spoken(_ count: Int, isOpen: Bool = false, language: String? = nil) -> String {
        isOpen ? GlamorText.string(.foldOpen, language: language, count) : GlamorText.string(.foldClosed, language: language, count)
    }

    public var body: some View {
        if Self.shows(count) {
            chip
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.spoken(count, isOpen: isOpen))
                // Read-only words: without this trait macOS gives the element no role (AXUnknown) and VoiceOver
                // speaks its name but not its kind. A row that combines its children still takes the phrase.
                .accessibilityAddTraits(.isStaticText)
        }
    }

    #if os(macOS)
    private var chip: some View {
        HStack(spacing: G.Space.markIcon) {
            Image(systemName: Self.symbol(isOpen: isOpen)).icon(Self.iconSide, weight: .semibold)
            Text(Self.shown(count)).font(G.Font.small.weight(.semibold)).monospacedDigit().lineLimit(1)
        }
        .foregroundStyle(Self.ink)
        .padding(.leading, Self.leadingPadding).padding(.trailing, Self.trailingPadding)
        .frame(minHeight: Self.minHeight)
        .background(Self.ground, in: Capsule())
        .fixedSize()
    }
    #else
    private var chip: some View {
        HStack(spacing: G.Space.markIcon * markScale) {
            Image(systemName: Self.symbol(isOpen: isOpen)).font(G.tiny.weight(.semibold))
                .frame(width: scaledIconSide, height: scaledIconSide)
                .accessibilityHidden(true)
            Text(Self.shown(count)).font(G.tiny.weight(.semibold)).monospacedDigit().lineLimit(1)
        }
        .foregroundStyle(Self.ink)
        .padding(.leading, Self.leadingPadding).padding(.trailing, Self.trailingPadding)
        .padding(.vertical, Self.verticalPadding)
        .background(Self.ground, in: Capsule())
        .fixedSize()
    }
    #endif
}
