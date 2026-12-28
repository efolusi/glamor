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
}
#endif
