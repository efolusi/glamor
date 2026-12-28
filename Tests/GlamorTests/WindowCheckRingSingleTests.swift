#if os(macOS)
import CoreGraphics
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

    // MARK: ring-single on synthetic pictures (RingSingleReading.swift, the code the window check runs)

    private static let ground: Ink = (1, 1, 1)
    private static let focus: Ink = (0.4784, 0.3059, 0.1686)   // G.focus, light
    private static let blue: Ink = (0.0, 0.40, 0.90)             // macOS's own focus ring, roughly
    private static let scale: CGFloat = 2
    /// Two capsule buttons in pixels at 2x, 10 px apart, as Save and Cancel sit.
    private static let save = CGRect(x: 20, y: 20, width: 80, height: 40)
    private static let cancel = CGRect(x: 110, y: 20, width: 80, height: 40)

    /// Glamor's capsule ring: 2 pt of `focus`, 2 pt outside the frame (4 px to 8 px at 2x).
    private func onRing(_ x: Int, _ y: Int, around r: CGRect, grow: CGFloat = 8) -> Bool {
        let a = r.insetBy(dx: -grow, dy: -grow)
        let d = roundedRectDistance(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5), a, radius: min(a.width, a.height) / 2)
        return d <= 0 && d > -4
    }

    /// macOS's square ring, about 3 pt outside the frame, 3 px wide.
    private func onSquare(_ x: Int, _ y: Int, around r: CGRect) -> Bool {
        let a = r.insetBy(dx: -6, dy: -6), b = r.insetBy(dx: -3, dy: -3)
        let p = CGPoint(x: x, y: y)
        return a.contains(p) && !b.contains(p)
    }

    private func grid(_ ink: @escaping (Int, Int) -> Ink) -> InkGrid { InkGrid(width: 220, height: 80, px: ink) }

    private func read(_ before: InkGrid, _ after: InkGrid, on frame: CGRect) -> SingleRingReading {
        singleRingReading(before: before, after: after, frame: frame, scale: Self.scale, shape: RingShape(name: "Cancel"), focus: Self.focus)
    }

    @Test func oneRingPasses() {
        let before = grid { _, _ in Self.ground }
        let after = grid { x, y in onRing(x, y, around: Self.cancel) ? Self.focus : Self.ground }
        let r = read(before, after, on: Self.cancel)
        #expect(r.foreign == 0 && r.outside == 0, "foreign \(r.foreign), outside \(r.outside)")
    }

    /// Tab from Save to Cancel: Save's ring goes back to the ground beside Cancel. That is one ring leaving, not a second ring.
    @Test func theNeighboursRingLeavingIsNotASecondRing() {
        let before = grid { x, y in onRing(x, y, around: Self.save) ? Self.focus : Self.ground }
        let after = grid { x, y in onRing(x, y, around: Self.cancel) ? Self.focus : Self.ground }
        let r = read(before, after, on: Self.cancel)
        #expect(r.foreign == 0 && r.outside == 0, "foreign \(r.foreign), outside \(r.outside)")
    }

    @Test func theSystemRingBesideGlamorsFails() {
        let before = grid { _, _ in Self.ground }
        let after = grid { x, y in
            onRing(x, y, around: Self.cancel) ? Self.focus : onSquare(x, y, around: Self.cancel) ? Self.blue : Self.ground
        }
        let r = read(before, after, on: Self.cancel)
        #expect(r.foreign > foreignAllowance, "foreign \(r.foreign)")
    }

    /// A ring in the right colour that sits 3 px further out than the shape allows.
    @Test func aRingOutsideItsShapeFails() {
        let before = grid { _, _ in Self.ground }
        let after = grid { x, y in onRing(x, y, around: Self.cancel, grow: 11) ? Self.focus : Self.ground }
        let r = read(before, after, on: Self.cancel)
        #expect(r.foreign == 0, "foreign \(r.foreign)")
        #expect(r.outside > 0, "outside \(r.outside)")
    }

    /// The modifiers that sit on the `Button` switch the system ring off; inside a style it reaches only the label.
    @Test func theSystemRingIsOffOnTheButton() throws {
        let focus = try read("Sources/Glamor/macOS/Focus.swift")
        #expect(focus.contains("content.focused($isFocused).environment(\\.fedFocus, isFocused).focusEffectDisabled()"))
        let reveal = try read("Sources/Glamor/macOS/SidebarScroll.swift")
        #expect(reveal.contains(".environment(\\.fedFocus, isFocused)\n            .focusEffectDisabled()"))
        // Every view in the Mac sources that takes focus with `.focused(...)` switches the system ring off within the same
        // modifier chain: on the line itself, the line before or one of the two after.
        let dir = Self.root.appendingPathComponent("Sources/Glamor/macOS")
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".swift") }
        var focusable = 0
        for file in files {
            let lines = try read("Sources/Glamor/macOS/\(file)").components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where line.contains(".focused(") && !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                focusable += 1
                let chain = lines[max(i - 1, 0)...min(i + 2, lines.count - 1)].joined(separator: "\n")
                #expect(chain.contains(".focusEffectDisabled()"), "\(file):\(i + 1) takes focus without switching the system ring off")
            }
        }
        #expect(focusable >= 9, "the scan found \(focusable) focusable views; it read the wrong folder")
    }
}
#endif
