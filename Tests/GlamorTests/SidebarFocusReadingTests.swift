#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// Where a button's keyboard focus can be read. Run 7 of v0.4.0 scrolled nothing because the reveal read
/// `@Environment(\.isFocused)` inside a `ButtonStyle`; this is the measurement that shows the value never turns true there.
/// The window is never ordered on screen: focus is moved through `@FocusState`, the same state a Tab key moves.
@MainActor
struct SidebarFocusReadingTests {
    @Observable final class Log {
        var lines: [String] = []
        var setFocus: ((String?) -> Void)?
    }

    struct EnvironmentReader: ViewModifier {
        let name: String
        let log: Log
        @Environment(\.isFocused) private var isFocused
        func body(content: Content) -> some View {
            content.onChange(of: isFocused) { log.lines.append("\(name) \(isFocused)") }
        }
    }

    struct CustomStyle: ButtonStyle {
        let log: Log
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.modifier(EnvironmentReader(name: "custom style body", log: log))
        }
    }

    struct Harness: View {
        let log: Log
        @FocusState var focus: String?
        var body: some View {
            VStack {
                Button(action: {}) { Text(verbatim: "plain").modifier(EnvironmentReader(name: "plain label", log: log)) }
                    .buttonStyle(.plain).focused($focus, equals: "plain")
                Button(action: {}) { Text(verbatim: "custom").modifier(EnvironmentReader(name: "custom style label", log: log)) }
                    .buttonStyle(CustomStyle(log: log)).focused($focus, equals: "custom")
            }
            .onAppear { log.setFocus = { focus = $0 } }
        }
    }

    @Test func theFocusEnvironmentReachesAPlainButtonAndNoCustomStyle() async throws {
        try FocusEnvironment.require()
        let log = Log()
        let view = NSHostingView(rootView: Harness(log: log))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 256, height: 120), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 256, height: 120)
        for _ in 0..<5 { try await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() }
        for name in ["plain", "custom"] {
            log.setFocus?(name)
            for _ in 0..<8 { try await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() }
        }
        #expect(log.lines.contains("plain label true"), "the environment is true under a plain button: \(log.lines)")
        #expect(!log.lines.contains { $0.hasPrefix("custom style") && $0.hasSuffix("true") },
                "the environment never turns true inside a custom ButtonStyle (body or label): \(log.lines)")
    }
}
#endif
