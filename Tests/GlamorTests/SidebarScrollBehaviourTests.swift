#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

@MainActor
struct SidebarScrollBehaviourTests {
    @Observable final class Frames {
        var rows: [String: CGRect] = [:]
        var reveal: RevealRow?
        var setFocus: ((String?) -> Void)?
        var focusSeen: String?
        var ids: [String: UUID] = [:]
        func id(_ n: String) -> UUID { if let i = ids[n] { return i }; let i = UUID(); ids[n] = i; return i }
    }

    struct Probe: View {
        let frames: Frames
        @Environment(\.revealRow) private var revealRow
        var body: some View {
            Color.clear.frame(height: 0).onAppear { frames.reveal = revealRow }
        }
    }

    struct Harness: View {
        let frames: Frames
        @State var width = G.Width.sidebar
        @State var selection = "r0"
        @FocusState var focus: String?
        let names = (0..<24).map { "r\($0)" }
        var body: some View {
            Sidebar(width: $width, onHide: {}) { Text(verbatim: "k") } content: {
                Probe(frames: frames)
                ForEach(names, id: \.self) { n in
                    SidebarItem(n, symbol: "circle", isSelected: selection == n) { selection = n }
                        .id(frames.id(n))
                        .focused($focus, equals: n)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("win")) } action: { frames.rows[n] = $0 }
                }
            } footer: { Text(verbatim: "f") }
            .coordinateSpace(name: "win")
            .onAppear { frames.setFocus = { focus = $0 } }
            .onChange(of: focus) { frames.focusSeen = focus }
        }
    }

    func settle(_ view: NSView) async {
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(60))
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
        }
    }

    @Test func probe() async throws {
        let frames = Frames()
        let view = NSHostingView(rootView: Harness(frames: frames))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 256, height: 680), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 256, height: 680)
        await settle(view)
        var out = ["view \(view.frame) fitting \(view.fittingSize)"]
        func report(_ tag: String) { out.append("\(tag): r0 \(frames.rows["r0"] ?? .zero) r12 \(frames.rows["r12"] ?? .zero) r23 \(frames.rows["r23"] ?? .zero)") }
        report("initial")
        out.append("reveal captured: \(frames.reveal != nil)")
        out.append("scrollviews: \(allScrollViews(view).map { "\($0.frame) doc \($0.documentView?.frame ?? .zero) off \($0.contentView.bounds.origin)" })")
        frames.reveal?.reveal(frames.id("r23"))
        await settle(view)
        report("after reveal r23")
        out.append("scrollviews: \(allScrollViews(view).map { "off \($0.contentView.bounds.origin)" })")
        frames.reveal?.reveal(frames.id("r0"))
        await settle(view)
        report("after reveal r0")
        window.orderOut(nil)
        frames.setFocus?("r23")
        await settle(view)
        out.append("programmatic focus r23: focusSeen \(String(describing: frames.focusSeen)) off \(allScrollViews(view).map { $0.contentView.bounds.origin.y }) r23 \(frames.rows["r23"] ?? .zero)")
        // Focus experiment: key window without ordering it on screen, then Tab events through the window.
        window.makeKey()
        out.append("isKey \(window.isKeyWindow) fka \(NSApplication.shared.isFullKeyboardAccessEnabled) firstResponder \(String(describing: window.firstResponder))")
        window.makeFirstResponder(view)
        for i in 0..<25 {
            window.selectNextKeyView(nil)
            await settle(view)
            if i % 4 == 0 { out.append("tab \(i): responder \(type(of: window.firstResponder as Any)) off \(allScrollViews(view).map { $0.contentView.bounds.origin.y })") }
        }
        try out.joined(separator: "\n").write(toFile: "/private/tmp/claude-501/exp/scroll.txt", atomically: true, encoding: .utf8)
    }

    func allScrollViews(_ v: NSView) -> [NSScrollView] {
        (v as? NSScrollView).map { [$0] } ?? [] + v.subviews.flatMap { allScrollViews($0) }
    }
}
#endif
