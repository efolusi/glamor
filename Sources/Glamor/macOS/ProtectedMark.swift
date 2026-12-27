#if os(macOS)
import SwiftUI

/// The one mark of a protected item: a small lock in the warning colour, alone, never a "Protected" pill. A list that keeps a column
/// for it gives that column `slot` points, so every row's next part lines up. It is its own VoiceOver element, named "Protected" in
/// the person's language, or by the caller's own sentence (`label`), which is also its tooltip.
public struct ProtectedMark: View {
    /// The glyph's box.
    public static let glyph = G.Icon.sm
    /// A list column's width for the mark.
    public static let slot = G.Icon.md
    /// What VoiceOver says and the tooltip shows.
    public let label: String

    public var body: some View {
        Image(systemName: "lock.fill").icon(Self.glyph).foregroundStyle(G.warn)
            .help(label)
            // Its own element, so VoiceOver reads it even where decorative icons are hidden.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }

    /// `label`: the caller's sentence; nil says "Protected" in the person's language.
    public init(label: String? = nil) {
        self.label = label ?? GlamorText.string(.protectedMark)
    }
}
#endif
