import SwiftUI

/// The back link of a panel header, with its crumb: "‹ Connections / Connection 12". The link goes back to the list the
/// page was opened from; the page's own name after the "/" is the panel's heading.
///
/// - The link is the link colour (`G.link`, 4.5:1 on the panel) with a chevron, never `accent` as text. It is a button
///   named "Back to Connections"; the chevron and the "/" are not read.
/// - Mac: at least 32 high (`control32`), the page's name `titleM`, 12 after the "/".
/// - iOS: the navigation bar's back, at least 44 high, 17 point and growing with Dynamic Type. The page's name is the
///   page's own heading there (`DetailPanel`'s title), so only the link is drawn.
/// - No motion: the page swaps when it is pressed.
public struct BackLink: View {
    /// The place the link goes back to, as the app shows it ("Connections").
    public let parent: String
    /// This page's name ("Connection 12"); nil draws the link alone.
    public let current: String?
    private let action: () -> Void

    /// Chevron to word: the controls' gap.
    public static let iconGap = G.Space.labelIcon
    /// The link's colour.
    static let ink = G.link
    #if os(macOS)
    /// The link's least height.
    public static let minHeight = G.Height.control32
    /// Link to "/", and "/" to the page's name.
    public static let crumbGap = G.Space.s12
    #else
    /// The link's least height: a touch target.
    public static let minHeight = G.touch
    #endif

    public init(_ parent: String, current: String? = nil, action: @escaping () -> Void) {
        self.parent = parent
        self.current = current
        self.action = action
    }

    /// What VoiceOver calls the link: "Back to Connections".
    static func spoken(_ parent: String, language: String? = nil) -> String {
        GlamorText.string(.backTo, language: language, parent)
    }

    #if os(macOS)
    public var body: some View {
        HStack(spacing: Self.crumbGap) {
            link
            if let current {
                Text(verbatim: "/").textStyle(.body).foregroundStyle(G.text3).accessibilityHidden(true)
                Text(current).textStyle(.titleM).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private var link: some View {
        Button(action: action) {
            HStack(spacing: Self.iconGap) {
                Image(systemName: "chevron.left").icon(G.Icon.md, weight: .medium)
                Text(parent).textStyle(.bodyMedium).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Self.ink)
            .frame(minHeight: Self.minHeight)
            .contentShape(Rectangle())
        }
        .plainFocusButton()
        .accessibilityLabel(Self.spoken(parent))
    }
    #else
    @ScaledMetric(relativeTo: .body) private var chevronSide: CGFloat = G.Icon.lg

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Self.iconGap) {
                Image(systemName: "chevron.left").font(G.headline).frame(width: chevronSide).accessibilityHidden(true)
                Text(parent).font(G.headline.weight(.regular)).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Self.ink)
            .frame(minHeight: Self.minHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.spoken(parent))
    }
    #endif
}
