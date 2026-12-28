#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// glamor#194: ToggleCard's switch and the two menus are AppKit controls under SwiftUI (`PlatformSwitch`, `NSPopUpButton`). They
/// take first responder and draw macOS's blue ring unless their `focusRingType` is `.none`; `.focusEffectDisabled()` does not
/// reach them. This hosts each part in a window that is never ordered on screen and reads the AppKit views under it.
@MainActor
struct SystemRingOffTests {
    enum Part: String, CaseIterable { case toggleCard, menuPicker, moreMenu }

    @ViewBuilder func view(_ part: Part) -> some View {
        switch part {
        case .toggleCard: ToggleCard(title: "Send reports", help: "Reports arrive each morning.", isOn: .constant(true))
        case .menuPicker: MenuPicker(title: "Daily", selection: .constant(0)) { Text(verbatim: "Daily").tag(0) }
        case .moreMenu: MoreMenu(label: "web-1") { Button("Open") {} }
        }
    }

    /// Every view under the hosting view that takes first responder.
    func responders(_ root: NSView) -> [NSView] {
        var found: [NSView] = [], stack = root.subviews
        while let v = stack.popLast() { stack.append(contentsOf: v.subviews); if v.acceptsFirstResponder { found.append(v) } }
        return found
    }

    @Test(arguments: Part.allCases) func theAppKitControlDrawsNoSystemRing(part: Part) async throws {
        let host = NSHostingView(rootView: view(part).padding(20).frame(width: 320))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 320, height: 120), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        for _ in 0..<12 { try? await Task.sleep(for: .milliseconds(50)); host.layoutSubtreeIfNeeded() }
        let controls = responders(host)
        #expect(!controls.isEmpty, "\(part.rawValue): no AppKit control takes first responder, so this test reads nothing")
        for c in controls {
            #expect(c.focusRingType == .none, "\(part.rawValue): \(type(of: c)) still draws macOS's focus ring")
        }
    }

    /// The bare `Switch` is a SwiftUI Button with Glamor's style, not an AppKit control: nothing under it takes first responder,
    /// and SwiftUI adds no `_FocusRingView` (the view it draws its own ring in, one per focusable view with the effect on; a
    /// plain `Button` beside it gets one, which proves the probe reads).
    @Test func theBareSwitchHasNoSystemRing() async throws {
        let host = NSHostingView(rootView: HStack { Button("A") {}; Switch(title: "Auto update", isOn: .constant(false)) }.padding(20))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 320, height: 120), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        for _ in 0..<12 { try? await Task.sleep(for: .milliseconds(50)); host.layoutSubtreeIfNeeded() }
        #expect(responders(host).isEmpty, "\(responders(host).map { type(of: $0) })")
        var rings: [NSView] = [], stack = host.subviews
        while let v = stack.popLast() { stack.append(contentsOf: v.subviews); if "\(type(of: v))" == "_FocusRingView" { rings.append(v) } }
        #expect(rings.count == 1, "one system ring view, the plain Button's; found \(rings.map(\.frame))")
        #expect(rings.allSatisfy { $0.frame.maxX < 60 }, "the system ring view sits on the plain Button, not the Switch: \(rings.map(\.frame))")
    }

    final class Responder: NSView { override var acceptsFirstResponder: Bool { true } }

    /// Two views overlap the probe equally (a focusable container and its child of the same frame): the child wins, so the
    /// container keeps its ring. A smaller child inside a larger container that overlaps the probe more is still the child's.
    @Test func onATieTheSmallerViewWins() {
        let root = NSView(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        let container = Responder(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        let child = Responder(frame: CGRect(x: 10, y: 10, width: 40, height: 20))
        let probe = NSView(frame: CGRect(x: 10, y: 10, width: 40, height: 20))
        root.addSubview(container); container.addSubview(child); root.addSubview(probe)
        #expect(systemRingTarget(under: root, matching: probe) === child)
        let same = Responder(frame: container.bounds)
        container.addSubview(same)
        probe.frame = root.bounds
        #expect(systemRingTarget(under: root, matching: probe) !== container, "the container lost its ring to a same-size child tie")
    }
}
#endif
