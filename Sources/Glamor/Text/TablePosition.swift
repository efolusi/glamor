import CoreGraphics
import Foundation

/// Where a long table is scrolled to: the first and last row in view (from 0) and the row count. It is shown as
/// "512–524 of 1,000" in the section head above the table and read by VoiceOver as "Rows 512 to 524 of 1,000".
public struct TablePosition: Equatable, Sendable {
    public let first: Int
    public let last: Int
    public let total: Int

    /// Tables of this many rows or more show the readout and the thumb (the Zoyya first-screen design: 1,000 or more).
    public static let threshold = 1000

    public init(first: Int, last: Int, total: Int) {
        self.first = first
        self.last = last
        self.total = total
    }

    /// The rows in view at a scroll `offset` (overscroll included) of rows `rowHeight` tall in a `viewport`. A row partly in
    /// view counts. Nil for an empty table.
    public init?(offset: CGFloat, viewport: CGFloat, rowHeight: CGFloat, total: Int) {
        guard total > 0, rowHeight > 0 else { return nil }
        let top = max(0, offset)
        let first = min(Int((top / rowHeight).rounded(.down)), total - 1)
        let end = Int(((top + max(viewport, 0)) / rowHeight).rounded(.up)) - 1
        self.init(first: first, last: min(max(end, first), total - 1), total: total)
    }

    /// Whether a table of `total` rows shows the readout.
    public static func shows(total: Int, from threshold: Int = threshold) -> Bool {
        total >= threshold
    }

    /// "512–524 of 1,000" in `language` (nil: the host app's language, then the person's).
    public func text(language: String? = nil) -> String {
        let code = GlamorText.code(language)
        return GlamorText.string(.tablePosition, language: code, number(first + 1, code), number(last + 1, code), number(total, code))
    }

    /// "Rows 512 to 524 of 1,000": what VoiceOver reads.
    public func spoken(language: String? = nil) -> String {
        let code = GlamorText.code(language)
        return GlamorText.string(.tablePositionSpoken, language: code, number(first + 1, code), number(last + 1, code), number(total, code))
    }

    private func number(_ n: Int, _ code: String) -> String {
        n.formatted(.number.locale(Locale(identifier: code)))
    }
}

/// A scroll thumb on a track the height of the viewport: proportional to the part in view, never shorter than `minimum`
/// (20, so it can be seen and grabbed in a list of 1,000), and running the whole track from the top to the end.
struct ScrollThumbGeometry: Equatable, Sendable {
    static let minimum: CGFloat = 20

    let length: CGFloat
    let y: CGFloat
    let track: CGFloat
    let range: CGFloat

    init(offset: CGFloat, viewport: CGFloat, content: CGFloat, track: CGFloat) {
        self.track = max(track, 0)
        range = max(content - viewport, 0)
        let proportional = content > 0 ? self.track * viewport / content : self.track
        length = min(self.track, max(Self.minimum, proportional))
        let fraction = range > 0 ? min(max(offset / range, 0), 1) : 0
        y = (self.track - length) * fraction
    }

    /// The scroll offset that puts the thumb's top at `thumbY`, kept inside the content.
    func offset(forThumbY thumbY: CGFloat) -> CGFloat {
        let room = track - length
        guard room > 0 else { return 0 }
        return min(max(thumbY / room, 0), 1) * range
    }
}
