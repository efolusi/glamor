#if os(macOS)
import Foundation
import Testing
@testable import Glamor

/// glamor#194: a focused control shows exactly one ring. macOS draws its own square blue ring unless the focusable view itself
/// (the `Button`, not the label a `ButtonStyle` draws) switches it off. The window check's `ring-single` measures that on screen;
/// these keep its copy of G.focus equal to the token and keep the switch-off on the views that sit on the button.
struct WindowCheckRingSingleTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func theWindowCheckReadsTheTokenFocusColour() throws {
        let script = try read("scripts/window/WindowCheck.swift")
        let c = GlamorTokens.Color.focusRingColor
        let light = "\"light\": (\(c.light.red), \(c.light.green), \(c.light.blue))"
        let dark = "\"dark\": (\(c.dark.red), \(c.dark.green), \(c.dark.blue))"
        #expect(script.contains(light), "focusInk light must be \(light)")
        #expect(script.contains(dark), "focusInk dark must be \(dark)")
    }

    @Test func ringModeRunsTheOneRingWalk() throws {
        let script = try read("scripts/window/WindowCheck.swift")
        #expect(script.contains("ringSingle(t, from: spec.before)"))
        #expect(script.contains("rings: componentsRings"))
        #expect(script.contains("rings: sidebarARings"))
    }

    /// The modifiers that sit on the `Button` switch the system ring off; inside a style it reaches only the label.
    @Test func theSystemRingIsOffOnTheButton() throws {
        let focus = try read("Sources/Glamor/macOS/Focus.swift")
        #expect(focus.contains("content.focused($isFocused).environment(\\.fedFocus, isFocused).focusEffectDisabled()"))
        let reveal = try read("Sources/Glamor/macOS/SidebarScroll.swift")
        #expect(reveal.contains(".environment(\\.fedFocus, isFocused)\n            .focusEffectDisabled()"))
        let fields = try read("Sources/Glamor/macOS/Controls.swift")
        #expect(fields.components(separatedBy: ".focused($focused)\n").count - 1
                == fields.components(separatedBy: ".focusEffectDisabled()   // the").count - 1,
                "every field with its own `focus` border switches the system ring off")
    }
}
#endif
