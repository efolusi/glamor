#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

@MainActor
struct SidebarFocusProbeTests {
    @Observable final class Log { var lines: [String] = []; var setFocus: ((String?) -> Void)?; var getFocus: (() -> String?)?; var rows: [String: CGRect] = [:] }

    struct Label: View {
        let name: String
        let log: Log
        @Environment(\.isFocused) private var isFocused
        var body: some View {
            Text(verbatim: name).onChange(of: isFocused) { log.lines.append("env isFocused \(name) -> \(isFocused)") }
        }
    }

    struct ScrollHarness: View {
        let log: Log
        @FocusState var focus: String?
        var body: some View {
            SidebarScroll {
                ForEach((0..<24).map { "r\($0)" }, id: \.self) { n in
                    Button(action: {}) { Text(verbatim: n).frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(SidebarItemStyle(isSelected: false)).focused($focus, equals: n)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("win")) } action: { log.rows[n] = $0 }
                }
            }
            .coordinateSpace(name: "win")
            .frame(height: 400)
            .onAppear { log.setFocus = { focus = $0 } }
        }
    }

    struct ProbeMod: ViewModifier {
        let name: String
        let log: Log
        @Environment(\.isFocused) private var isFocused
        func body(content: Content) -> some View {
            content.onChange(of: isFocused) { log.lines.append("\(name) isFocused -> \(isFocused)") }
        }
    }
    struct StyleLevel: ButtonStyle {
        let log: Log
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.modifier(ProbeMod(name: "style-level", log: log))
        }
    }
    struct Where: View {
        let log: Log
        @FocusState var focus: String?
        var body: some View {
            VStack {
                Button(action: {}) { Text(verbatim: "x").modifier(ProbeMod(name: "label-level-plain", log: log)) }
                    .buttonStyle(.plain).focused($focus, equals: "x")
                Button(action: {}) { Text(verbatim: "y") }
                    .buttonStyle(StyleLevel(log: log)).focused($focus, equals: "y")
                Button(action: {}) { Text(verbatim: "z").modifier(ProbeMod(name: "label-level-in-style", log: log)) }
                    .buttonStyle(StyleLevel(log: log)).focused($focus, equals: "z")
                Button(action: {}) { Text(verbatim: "w") }
                    .modifier(ProbeMod(name: "outside-button", log: log)).focused($focus, equals: "w")
            }.onAppear { log.setFocus = { focus = $0 }; log.getFocus = { focus } }
        }
    }

    @Test func whereIsFocusVisible() async throws {
        let log = Log()
        let view = NSHostingView(rootView: Where(log: log))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 256, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 256, height: 300)
        for n in [Optional("x"), "y", "z", "w", nil] {
            try await Task.sleep(for: .milliseconds(200))
            log.lines.append("set \(String(describing: n))")
            log.setFocus?(n)
            for _ in 0..<6 { try await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() }
            log.lines.append("  focus state after settle: \(String(describing: log.getFocus?()))")
        }
        try log.lines.joined(separator: "\n").write(toFile: "/private/tmp/claude-501/exp/where.txt", atomically: true, encoding: .utf8)
    }

    struct RingHarness: View {
        let log: Log
        @FocusState var focus: String?
        var body: some View {
            VStack(spacing: 8) {
                Button(action: {}) { Text(verbatim: "styled").frame(maxWidth: .infinity, alignment: .leading) }
                    .buttonStyle(SidebarItemStyle(isSelected: false)).focused($focus, equals: "s")
                Button(action: {}) { Text(verbatim: "plain-ring").frame(maxWidth: .infinity, alignment: .leading).modifier(FocusRing(radius: 8, inside: true)) }
                    .buttonStyle(.plain).focused($focus, equals: "p")
            }
            .padding(8).background(Color.white)
            .onAppear { log.setFocus = { focus = $0 } }
        }
    }

    func pixels(_ view: NSView) -> [UInt8] {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return [] }
        view.cacheDisplay(in: view.bounds, to: rep)
        return Array(UnsafeBufferPointer(start: rep.bitmapData, count: rep.bytesPerRow * rep.pixelsHigh))
    }

    @Test func doesTheRingDraw() async throws {
        let log = Log()
        let view = NSHostingView(rootView: RingHarness(log: log))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 256, height: 120), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 256, height: 120)
        func settle() async { for _ in 0..<8 { try? await Task.sleep(for: .milliseconds(60)); view.layoutSubtreeIfNeeded() } }
        await settle()
        let none = pixels(view)
        var out = ["pixels \(none.count)"]
        for n in ["s", "p"] {
            log.setFocus?(n)
            await settle()
            let with = pixels(view)
            let diff = zip(none, with).filter { $0 != $1 }.count
            out.append("focus \(n): differing bytes \(diff)")
        }
        try out.joined(separator: "\n").write(toFile: "/private/tmp/claude-501/exp/ring.txt", atomically: true, encoding: .utf8)
    }

    struct Harness: View {
        let log: Log
        @FocusState var focus: String?
        var body: some View {
            VStack {
                ForEach(["a", "b", "c"], id: \.self) { n in
                    Button(action: {}) { Label(name: n, log: log) }.buttonStyle(.plain).focused($focus, equals: n)
                }
                ForEach(["d", "e"], id: \.self) { n in
                    Button(action: {}) { Text(verbatim: n) }.buttonStyle(SidebarItemStyle(isSelected: false)).focused($focus, equals: n)
                }
            }
            .onAppear { log.setFocus = { focus = $0 } }
            .onChange(of: focus) { log.lines.append("focus state -> \(String(describing: focus))") }
        }
    }

    @Test func realChain() async throws {
        let log = Log()
        let view = NSHostingView(rootView: ScrollHarness(log: log))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 256, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 256, height: 400)
        func settle() async { for _ in 0..<8 { try? await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() } }
        await settle()
        var out = ["initial r23 \(log.rows["r23"] ?? .zero) r0 \(log.rows["r0"] ?? .zero)"]
        log.setFocus?("r23")
        await settle()
        out.append("focus r23: r23 \(log.rows["r23"] ?? .zero) r0 \(log.rows["r0"] ?? .zero)")
        log.setFocus?("r12")
        await settle()
        out.append("focus r12: r12 \(log.rows["r12"] ?? .zero)")
        try out.joined(separator: "\n").write(toFile: "/private/tmp/claude-501/exp/chain.txt", atomically: true, encoding: .utf8)
    }

    @Test func probe() async throws {
        let log = Log()
        let view = NSHostingView(rootView: Harness(log: log))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 256, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        for n in ["b", "c", nil, "e"] {
            log.setFocus?(n)
            for _ in 0..<8 { try await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() }
        }
        try log.lines.joined(separator: "\n").write(toFile: "/private/tmp/claude-501/exp/focus.txt", atomically: true, encoding: .utf8)
    }
}
#endif
