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

    /// The no-copper check of the accent short run reads design-tokens' copper accent values; this pins its list to the tokens.
    @Test func theWindowCheckKnowsTheCopperValues() throws {
        let script = try read("scripts/window/WindowCheck.swift")
        func hex(_ c: GlamorTokens.RGBA) -> String {
            String(format: "#%02X%02X%02X", Int((c.red * 255).rounded()), Int((c.green * 255).rounded()), Int((c.blue * 255).rounded()))
        }
        let T = GlamorTokens.Color.self
        for (name, value) in [("accent.light", T.accent.light), ("accentHover.light", T.accentHover.light), ("accentActive.light", T.accentActive.light),
                              ("accentEdge.light", T.accentEdge.light), ("accentEdge.dark", T.accentEdge.dark), ("accentEdge.increasedDark", T.accentEdge.increasedDark),
                              ("accentText.light", T.accentText.light), ("accentText.dark", T.accentText.dark), ("accentSubtleFg.light", T.accentSubtleFg.light),
                              ("accentSubtleFg.dark", T.accentSubtleFg.dark), ("focusRingColor.light", T.focusRingColor.light), ("focusRingColor.dark", T.focusRingColor.dark)] {
            #expect(script.contains("(\"\(name)\", \"\(hex(value))\")"), "copperInk must hold \(name) \(hex(value))")
        }
        // The status colours the scan leaves out, each with its card.
        for (name, ink) in [("success600", T.success600), ("warning600", T.warning600), ("danger600", T.danger600)] {
            for (mode, value, card) in [("light", ink.light, T.surfaceCard.light), ("dark", ink.dark, T.surfaceCard.dark),
                                        ("increasedLight", ink.increasedLight, T.surfaceCard.light), ("increasedDark", ink.increasedDark, T.surfaceCard.dark)] {
                #expect(script.contains("(\"\(name).\(mode)\", \"\(hex(value))\", \"\(hex(card))\")"), "statusInk must hold \(name).\(mode) \(hex(value)) on \(hex(card))")
            }
        }
        // ring-single reads the gallery's ring colour, and a mode such as dark-increased reads as dark.
        #expect(script.contains("ProcessInfo.processInfo.environment[\"GLAMOR_FOCUS_INK\"]"))
        #expect(script.contains("focusInk[theme.hasPrefix(\"dark\") ? \"dark\" : \"light\"]"))
        let shell = try read("scripts/check-window.sh")
        #expect(shell.contains("GLAMOR_FOCUS_INK=\"$ink\""))
        #expect(shell.contains("sed -n 's/^accent-focus: //p'"))
    }

    @Test func ringModeRunsTheOneRingWalk() throws {
        let script = try read("scripts/window/WindowCheck.swift")
        #expect(script.contains("ringSingle(t, from: spec.before)"))
        #expect(script.contains("rings: componentsRings"))
        #expect(script.contains("rings: sidebarARings"))
    }

    /// The short run's arguments: `--print-args` stops before the build and prints how they were read, so this runs no window.
    private func parse(_ arguments: [String]) throws -> (status: Int32, out: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [Self.root.appendingPathComponent("scripts/check-window.sh").path, "--print-args"] + arguments
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        try p.run()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
    }

    @Test func theShortRunReadsOnePartInOneScene() throws {
        let one = try parse(["--scene", "components", "--only-ring", "Send reports"])
        #expect(one.status == 0 && one.out == "strict=0\tscene=components\tonly-ring=Send reports\tstrings=0\taccent=\tincrease-contrast=0\tpictures=0\n", "\(one)")
        #expect(try parse(["--strict"]).out == "strict=1\tscene=\tonly-ring=\tstrings=0\taccent=\tincrease-contrast=0\tpictures=0\n")
        #expect(try parse(["--only-ring", "Save"]).status == 2, "--only-ring without --scene")
        #expect(try parse(["--scene", "marks", "--only-ring", "Save"]).status == 2, "a scene with no ring mode")
        let two = try parse(["--scene", "components", "--only-ring", "Send reports", "--only-ring", "Auto update"])
        #expect(two.out == "strict=0\tscene=components\tonly-ring=Send reports | Auto update\tstrings=0\taccent=\tincrease-contrast=0\tpictures=0\n", "\(two)")
        let comma = try parse(["--scene", "sidebar-a", "--only-ring", "Alex Morgan, Local · on this Mac"])
        #expect(comma.out == "strict=0\tscene=sidebar-a\tonly-ring=Alex Morgan, Local · on this Mac\tstrings=0\taccent=\tincrease-contrast=0\tpictures=0\n", "a comma is part of a name")
        #expect(try parse(["--only-ring"]).status == 2, "--only-ring with no name")
        #expect(try parse(["--scene", "components", "--only-ring", ""]).status == 2, "--only-ring with an empty name")
        #expect(try parse(["--bogus"]).status == 2)
        let strings = try parse(["--scene", "components", "--strings", "--only-ring", "Send reports"])
        #expect(strings.out == "strict=0\tscene=components\tonly-ring=Send reports\tstrings=1\taccent=\tincrease-contrast=0\tpictures=0\n", "\(strings)")
        #expect(try parse(["--scene", "profile", "--strings"]).status == 0, "--strings alone works on any scene")
        #expect(try parse(["--strings"]).status == 2, "--strings without --scene")
        #expect(try parse(["--scene", "components"]).status == 2, "--scene alone runs nothing")
    }

    /// `--accent` runs the components scene's strings and the named rings in the gallery's accent theme; a wrong value exits 2.
    @Test func theAccentShortRunReadsItsTheme() throws {
        let olive = try parse(["--accent", "olive", "--only-ring", "Send reports"])
        #expect(olive.out == "strict=0\tscene=components\tonly-ring=Send reports\tstrings=1\taccent=olive\tincrease-contrast=0\tpictures=0\n", "\(olive)")
        let high = try parse(["--accent", "copper", "--only-ring", "Save", "--increase-contrast"])
        #expect(high.out == "strict=0\tscene=components\tonly-ring=Save\tstrings=1\taccent=copper\tincrease-contrast=1\tpictures=0\n", "\(high)")
        #expect(try parse(["--accent", "teal", "--only-ring", "Save"]).status == 2, "an accent the gallery does not know")
        #expect(try parse(["--accent"]).status == 2, "--accent with no name")
        #expect(try parse(["--accent", "olive"]).status == 2, "--accent with no ring part")
        #expect(try parse(["--accent", "olive", "--scene", "marks", "--only-ring", "Save"]).status == 2, "another scene")
        #expect(try parse(["--increase-contrast"]).status == 2, "--increase-contrast without --accent")
        let sidebar = try parse(["--accent", "olive", "--scene", "sidebar-a", "--only-ring", "Home"])
        #expect(sidebar.out == "strict=0\tscene=sidebar-a\tonly-ring=Home\tstrings=1\taccent=olive\tincrease-contrast=0\tpictures=0\n", "a ring scene other than components: \(sidebar)")
        let script = try read("scripts/window/WindowCheck.swift")
        #expect(script.contains("case \"shot\":"))
        #expect(script.contains("case \"ring-single\": ringSingleMode(target)"))
    }

    /// `--pictures` saves one whole window of any scene in light, dark and dark Increase contrast, in the gallery's theme;
    /// it needs no ring and no focusable part, and goes with no other short run.
    @Test func thePicturesShortRunTakesAnyScene() throws {
        let marks = try parse(["--scene", "marks", "--accent", "olive", "--pictures"])
        #expect(marks.status == 0 && marks.out == "strict=0\tscene=marks\tonly-ring=\tstrings=0\taccent=olive\tincrease-contrast=0\tpictures=1\n", "\(marks)")
        let plain = try parse(["--scene", "profile", "--pictures"])
        #expect(plain.status == 0 && plain.out == "strict=0\tscene=profile\tonly-ring=\tstrings=0\taccent=\tincrease-contrast=0\tpictures=1\n", "\(plain)")
        #expect(try parse(["--pictures"]).status == 2, "--pictures without --scene")
        #expect(try parse(["--scene", "nope", "--pictures"]).status == 2, "a scene the helper does not know")
        #expect(try parse(["--scene", "sidebar-b", "--pictures"]).status == 0, "every known scene, not only the first")
        #expect(try parse(["--accent", "olive", "--pictures"]).status == 2, "--pictures with --accent but no --scene")
        #expect(try parse(["--scene", "components", "--pictures", "--only-ring", "Save"]).status == 2, "--pictures with --only-ring")
        #expect(try parse(["--scene", "components", "--pictures", "--strings"]).status == 2, "--pictures with --strings")
        #expect(try parse(["--scene", "marks", "--accent", "olive", "--pictures", "--increase-contrast"]).status == 2,
                "--increase-contrast with --pictures (the pictures already hold dark Increase contrast)")
        let script = try read("scripts/window/WindowCheck.swift")
        #expect(script.contains("check(\"picture\""), "a copper picture still prints a CHECK line, so the run is not silent")
    }

    /// target-row measures the ToggleCard's row only: run 3 of v0.6.1 read the bare "Auto update" switch as the card row, because
    /// the block chose every expected AXCheckBox. Exactly one entry, the card's "Send reports", is marked `cardRow`, and the
    /// block reads that mark, not the role.
    @Test func onlyTheToggleCardSwitchIsReadAsTheCardRow() throws {
        let script = try read("scripts/window/WindowCheck.swift")
        let marked = script.components(separatedBy: "\n").filter { $0.contains("Expected(") && $0.contains("cardRow: true") }
        #expect(marked.count == 1 && marked[0].contains("Expected(name: switchName,"), "\(marked)")
        #expect(script.contains("let switchName = \"Send reports\""))
        let bare = try #require(script.components(separatedBy: "\n").first { $0.contains("Expected(name: switchBareName,") })
        #expect(!bare.contains("cardRow"), "the bare Switch has no card row")
        let block = try #require(script.range(of: "// The card's row: the title, the help line and the switch together."))
        let before = script[script.index(block.lowerBound, offsetBy: -60)..<block.lowerBound]
        #expect(before.contains("if e.cardRow {"), "target-row must be chosen by the card mark, not by role: \(before)")
        #expect(!script.contains("if e.role == \"AXCheckBox\" {\n            // The card's row"))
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

    // MARK: a field: the ring is its box's border, the caret blinks in its text frame

    /// The search field at 2x: a 364 by 16 text frame in a 40 high box with radius 12, 36 before the text and 12 on the
    /// other sides (the components scene's numbers, scaled down to fit: 100 by 16 here).
    private static let fieldText = CGRect(x: 92, y: 24, width: 200, height: 32)
    private static let fieldShape = RingShape(name: "Search hosts", radius: 12, box: (top: 12, leading: 36, bottom: 12, trailing: 12))
    private static var fieldBox: CGRect { CGRect(x: 92 - 72, y: 0, width: 200 + 96, height: 80) }

    private func onBoxRing(_ x: Int, _ y: Int, grow: CGFloat = 0) -> Bool {
        let a = Self.fieldBox.insetBy(dx: -grow, dy: -grow)
        let d = roundedRectDistance(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5), a, radius: 24 + grow)
        return d <= 0 && d > -4
    }

    private func fieldGrid(_ ink: @escaping (Int, Int) -> Ink) -> InkGrid { InkGrid(width: 340, height: 90, px: ink) }

    /// The box's ring plus a blue caret at the start of the text: one ring. The v0.6.1 run read 358 pixels outside and 128 foreign
    /// here, because the shape was the text frame grown 14 on every side, which leaves out the box's leading 36 and its corners.
    @Test func aFieldsBoxRingAndCaretAreOneRing() {
        let before = fieldGrid { _, _ in Self.ground }
        let after = fieldGrid { x, y in
            if x >= 92 && x < 95 && y >= 26 && y < 54 { return Self.blue }   // the caret
            return onBoxRing(x, y) ? Self.focus : Self.ground
        }
        let r = singleRingReading(before: before, after: after, frame: Self.fieldText, scale: Self.scale, shape: Self.fieldShape, focus: Self.focus)
        #expect(r.foreign == 0 && r.outside == 0, "foreign \(r.foreign), outside \(r.outside)")
        let old = singleRingReading(before: before, after: after, frame: Self.fieldText, scale: Self.scale,
                                    shape: RingShape(name: "Search hosts", radius: 12, reach: 14), focus: Self.focus)
        #expect(old.outside > 0, "the old shape left out the box's leading side")
    }

    /// The system ring around a field's box still fails: it is blue and it sits outside the box.
    @Test func theSystemRingAroundAFieldFails() {
        let before = fieldGrid { _, _ in Self.ground }
        let after = fieldGrid { x, y in onBoxRing(x, y) ? Self.focus : onBoxRing(x, y, grow: 6) ? Self.blue : Self.ground }
        let r = singleRingReading(before: before, after: after, frame: Self.fieldText, scale: Self.scale, shape: Self.fieldShape, focus: Self.focus)
        #expect(r.foreign > foreignAllowance, "foreign \(r.foreign)")
        #expect(r.outside > 0, "outside \(r.outside)")
    }

    /// The parts the v0.6.1 window check caught with a system ring: AppKit controls under a Menu (NSPopUpButton), which
    /// `.focusEffectDisabled()` does not reach. ToggleCard's switch is Glamor's Switch, a Button with one ring.
    @Test func theMenusSwitchTheSystemRingOff() throws {
        let probe = try read("Sources/Glamor/macOS/SystemRingOff.swift")
        #expect(probe.contains("control.focusRingType = .none"))
        for file in ["Lists.swift"] {   // Controls.swift: below, with its switch
            let source = try read("Sources/Glamor/macOS/\(file)")
            let menus = source.components(separatedBy: ".menuStyle(.borderlessButton)").count - 1
            let off = source.components(separatedBy: ".systemRingOff()").count - 1
            #expect(menus > 0 && off == menus, "\(file): \(menus) menus, \(off) with systemRingOff()")
        }
        let controls = try read("Sources/Glamor/macOS/Controls.swift")
        #expect(!controls.contains(".toggleStyle(.switch)"), "a .switch Toggle would bring back PlatformSwitch and its ring")
        #expect(controls.components(separatedBy: ".systemRingOff()").count - 1 == 1, "the menu picker in Controls.swift takes systemRingOff()")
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
