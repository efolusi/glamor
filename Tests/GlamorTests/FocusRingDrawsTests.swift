#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// A focused button draws its 2-pt `focus` ring. The ring reads the focus of the view it sits in, and the views that draw it
/// (`SidebarItemStyle`, `SidebarSearchStyle`, `PlainFocusStyle`, the button styles) draw it inside a `ButtonStyle`, where
/// `@Environment(\.isFocused)` can stay false. This renders each with focus moved through `@FocusState` and compares the pixels
/// with the same button unfocused: a ring that never draws changes none. Before `focusFed()` every styled kind below changed 0
/// bytes (the control, a ring on a plain button's label, changed 12711). The sidebar's row, header, rail item and search draw
/// through `revealWhenFocused()`; the others through the public modifiers (`primaryButton()` and the rest), which apply their style and `focusFed()` together. The window is never ordered on screen.
@MainActor
struct FocusRingDrawsTests {
    enum Kind: String, CaseIterable { case ringOnLabel, sidebarItem, sidebarSearch, plainFocus, primary, secondary, ghost
        // `.glassButton` on macOS 26 is the system's `.glass`, which draws the system's own ring and not `FocusRing`: not measured here.
        // The library owns the Button of these, so they feed the focus themselves, with no `focusFed()` here.
        case glassMainAction, profileCardRow, profileCardAvatar, listRow, chipRow, copyButton, switchControl, checkbox, liveSwitch
        // Not a button: the opened message of a CheckList takes focus so that ⌘C copies it.
        case checkMessage }

    struct Harness: View {
        let kind: Kind
        let setFocus: (@escaping (Bool) -> Void) -> Void
        @FocusState var focused: Bool

        var body: some View {
            Group {
                switch kind {
                case .ringOnLabel:
                    // The control: the ring modifier on the label of a plain button, which is where the environment value is true.
                    Button(action: {}) { Text(verbatim: "Label").padding(8).frame(maxWidth: .infinity, alignment: .leading).focusRing(G.Radius.r8) }
                        .buttonStyle(.plain)
                case .sidebarItem:
                    SidebarItem("Row", symbol: "circle", isSelected: false) {}
                case .sidebarSearch:
                    SidebarSearch(action: {})
                case .plainFocus:
                    Button(action: {}) { Text(verbatim: "Plain").padding(8).frame(maxWidth: .infinity, alignment: .leading) }
                        .plainFocusButton(G.Radius.r8)
                case .primary:
                    Button(action: {}) { Text(verbatim: "Primary") }.primaryButton()
                case .ghost:
                    Button(action: {}) { Text(verbatim: "Ghost") }.ghostButton()
                case .glassMainAction:
                    Button(action: {}) { Text(verbatim: "Deploy") }.glassMainAction()
                case .profileCardRow:
                    ProfileCard(name: "Ayu", detail: "Local", style: .row) { Text(verbatim: "menu") }
                case .profileCardAvatar:
                    ProfileCard(name: "Ayu", detail: "Local", style: .avatar) { Text(verbatim: "menu") }
                case .listRow:
                    CardList { ListRow(action: {}) { Text(verbatim: "Row") } }
                case .chipRow:
                    ChipRow(chips: ["prod"], selection: .constant(nil))
                case .copyButton:
                    CopyButton(text: "x")
                case .secondary:
                    Button(action: {}) { Text(verbatim: "Secondary") }.secondaryButton()
                case .switchControl:
                    Switch(title: "Switch", isOn: .constant(true))
                case .checkbox:
                    Checkbox("Checkbox", isOn: .constant(true))
                case .liveSwitch:
                    LiveSwitch("Live", isOn: .constant(true))
                case .checkMessage:
                    Text(verbatim: "Refused").modifier(SupportText(text: "Refused"))
                }
            }
            .focused($focused)
            .padding(12).frame(width: 240, height: 80).background(Color.white)
            .onAppear { setFocus { focused = $0 } }
        }
    }

    func pixels(_ view: NSView) -> [UInt8] {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return [] }
        view.cacheDisplay(in: view.bounds, to: rep)
        return Array(UnsafeBufferPointer(start: rep.bitmapData, count: rep.bytesPerRow * rep.pixelsHigh))
    }

    /// How many bytes of the render change when the button takes focus.
    func changedBytes(_ kind: Kind) async -> Int {
        var set: ((Bool) -> Void)?
        let view = NSHostingView(rootView: Harness(kind: kind) { set = $0 })
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 240, height: 80), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 240, height: 80)
        func settle() async { for _ in 0..<8 { try? await Task.sleep(for: .milliseconds(50)); view.layoutSubtreeIfNeeded() } }
        await settle()
        let before = pixels(view)
        set?(true)
        await settle()
        let after = pixels(view)
        return zip(before, after).filter { $0 != $1 }.count
    }

    @Test(arguments: Kind.allCases) func aFocusedButtonDrawsItsRing(kind: Kind) async throws {
        try FocusEnvironment.require()
        let changed = await changedBytes(kind)
        #expect(changed > 200, "\(kind.rawValue): \(changed) bytes of the render changed when it took focus (a 2 pt ring changes thousands)")
    }

    /// Every `Button` the library gives a style that draws a ring is fed its focus, or the ring never draws. A `Button` is fed by
    /// `focusFed()` or, in the sidebar, `revealWhenFocused()`, on the line of its `buttonStyle(` or the three after it.
    @Test func everyButtonStyleSiteInTheLibraryIsFocusFed() throws {
        var sites = 0
        for (name, lines) in try sourceFiles() {
            for (i, line) in lines.enumerated() where line.contains("buttonStyle(") && !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                sites += 1
                let near = lines[i..<min(i + 4, lines.count)].joined(separator: "\n")
                #expect(near.contains(".focusFed()") || near.contains(".revealWhenFocused()"),
                        "\(name):\(i + 1) gives a Button a style and does not feed it its focus: \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        #expect(sites >= 12, "the scan found \(sites) sites: the folders or the pattern moved")
    }

    /// The looks that draw a ring are `internal`, so an app cannot write `.buttonStyle(.primary)` and get no ring: it calls
    /// `primaryButton()`, `secondaryButton()`, `ghostButton()`, `plainFocusButton()`, `rowButton()` or `chipButton()`, which apply the
    /// style and the feed together. Outside the three files that define those modifiers no source names one of the styles.
    @Test func noPublicButtonStyleAndNoRingStyleNamedOutsideItsModifier() throws {
        let ringStyles = ["PrimaryButtonStyle", "SecondaryButtonStyle", "GhostButtonStyle", "PlainFocusStyle", "RowStyle", "ChipStyle"]
        let definers: Set<String> = ["Buttons.swift", "Focus.swift", "Lists.swift"]
        for (name, lines) in try sourceFiles() {
            for (i, line) in lines.enumerated() where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                #expect(!(line.contains("public struct") && line.contains(": ButtonStyle")), "\(name):\(i + 1) is a public ButtonStyle: an app could use it without the feed")
                #expect(!line.contains("ButtonStyle where Self =="), "\(name):\(i + 1) is a static style member: `.buttonStyle(.x)` would skip the feed")
                if !definers.contains(name), line.contains("buttonStyle(") {
                    #expect(!ringStyles.contains { line.contains($0) }, "\(name):\(i + 1) applies a ring style by hand: use its modifier")
                }
            }
        }
    }

    private func sourceFiles() throws -> [(String, [String])] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        var files: [(String, [String])] = []
        for sub in ["Glamor/macOS", "Glamor/Glass", "GlamorGallery", "GlamorGallery/Scenes"] {
            let dir = root.appendingPathComponent(sub)
            for url in try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) where url.pathExtension == "swift" {
                files.append((url.lastPathComponent, try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")))
            }
        }
        return files
    }
}
#endif
