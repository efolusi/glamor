#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// A focus ring a card's clip would cut is a ring a person cannot see whole (WCAG 2.4.7; the release window check of v0.9.0 saw the
/// first DataTable header's ring cut on its leading side). Each case renders a part at the top-left corner of the render with its
/// first focusable part focused, and reads where the pixels changed: every changed pixel must lie inside the part's own box with
/// a card's corner (G.Radius.r12) cut off, which is the clip a card or a table in a card puts around it.
@MainActor
struct RingInsideClipTests {
    enum Kind: String, CaseIterable { case dataTableHeader, detailPanelCopy }

    struct Row: Identifiable { let id: Int; let name: String }

    /// The part's size; it is drawn at (0, 0) of a white render one card corner larger on every side, so a ring outside it shows.
    static let size = CGSize(width: 360, height: 220)
    static let margin: CGFloat = 12

    struct Harness: View {
        let kind: Kind
        let setFocus: (@escaping (Bool) -> Void) -> Void
        @FocusState var focused: Bool

        var body: some View {
            Group {
                switch kind {
                case .dataTableHeader:
                    DataTable(columns: [DataTableColumn(title: "Name"), DataTableColumn(title: "Size", width: 80)],
                              items: [Row(id: 0, name: "web-1"), Row(id: 1, name: "web-2")], selection: .constant(nil),
                              sort: .constant(DataTableSort(column: "Name"))) { r in
                        Text(verbatim: r.name)
                        Text(verbatim: "1")
                    }
                case .detailPanelCopy:
                    DetailPanel(title: "web-1") { DetailCopyField("ID", value: "9f86d081884c7d659a2f") }
                }
            }
            .focused($focused)
            .frame(width: RingInsideClipTests.size.width, height: RingInsideClipTests.size.height)
            .padding(RingInsideClipTests.margin)
            .background(Color.white)
            .onAppear { setFocus { focused = $0 } }
        }
    }

    /// Whether a point (in points) lies inside `rect` with corners of radius `radius` cut off.
    static func inside(_ p: CGPoint, _ rect: CGRect, radius: CGFloat) -> Bool {
        guard rect.contains(p) else { return false }
        let cx = min(max(p.x, rect.minX + radius), rect.maxX - radius)
        let cy = min(max(p.y, rect.minY + radius), rect.maxY - radius)
        return hypot(p.x - cx, p.y - cy) <= radius
    }

    /// The points whose pixels change when the part takes focus, at their pixel centres.
    func changedPoints(_ kind: Kind) async -> [CGPoint] {
        var set: ((Bool) -> Void)?
        let full = CGSize(width: Self.size.width + 2 * Self.margin, height: Self.size.height + 2 * Self.margin)
        let view = NSHostingView(rootView: Harness(kind: kind) { set = $0 })
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: full), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(origin: .zero, size: full)
        func settle() async { for _ in 0..<8 { try? await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() } }
        func shot() -> NSBitmapImageRep? {
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
            view.cacheDisplay(in: view.bounds, to: rep)
            return rep
        }
        await settle()
        guard let before = shot() else { return [] }
        set?(true)
        await settle()
        guard let after = shot(), let a = before.bitmapData, let b = after.bitmapData else { return [] }
        let scale = CGFloat(after.pixelsWide) / full.width
        let bpp = after.bitsPerPixel / 8
        var points: [CGPoint] = []
        for y in 0..<after.pixelsHigh {
            for x in 0..<after.pixelsWide {
                let i = y * after.bytesPerRow + x * bpp
                if (0..<min(bpp, 3)).contains(where: { a[i + $0] != b[i + $0] }) {
                    points.append(CGPoint(x: (CGFloat(x) + 0.5) / scale, y: (CGFloat(y) + 0.5) / scale))
                }
            }
        }
        return points
    }

    @Test(arguments: Kind.allCases) func theFocusRingStaysInsideACardsClip(kind: Kind) async throws {
        try FocusEnvironment.require()
        let points = await changedPoints(kind)
        #expect(points.count > 50, "\(kind.rawValue): \(points.count) pixels changed on focus: no ring drew")
        let box = CGRect(origin: CGPoint(x: Self.margin, y: Self.margin), size: Self.size)
        let out = points.filter { !Self.inside($0, box, radius: G.Radius.r12) }
        let xs = points.map(\.x), ys = points.map(\.y)
        #expect(out.isEmpty, "\(kind.rawValue): \(out.count) changed pixels lie outside the part's clip, the first at \(out.first.map { "\($0)" } ?? "-"); changes span x \(xs.min() ?? 0)...\(xs.max() ?? 0), y \(ys.min() ?? 0)...\(ys.max() ?? 0), the part is \(box)")
    }
}
#endif
