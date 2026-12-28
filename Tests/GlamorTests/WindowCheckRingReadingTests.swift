#if os(macOS)
import Foundation
import Testing

/// The `ring` mode of the window check compares two captures of a control's frame. The window check is the owner's sitting, so
/// the comparison itself is compiled here from the script's own source (`Shot`, `lum`, `ratio`, `ringReading`) and run on
/// drawn captures: a ring of 2 pt in the focus colour, no ring, and a ring too faint to count.
struct WindowCheckRingReadingTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func slice(_ text: String, from start: String, to end: String) throws -> String {
        let a = try #require(text.range(of: start), "no \(start) in WindowCheck.swift")
        let b = try #require(text[a.upperBound...].range(of: end), "no \(end) after \(start)")
        return String(text[a.lowerBound..<b.lowerBound])
    }

    private func run(_ driver: String) throws -> [String] {
        let source = try String(contentsOf: Self.root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        let shot = try slice(source, from: "struct Shot {", to: "func hex(")
        let reading = try slice(source, from: "struct RingReading {", to: "/// The focus ring after a real Tab key.")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ring-reading-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("main.swift")
        try ("import Foundation\nimport CoreGraphics\n" + shot + reading + driver).write(to: file, atomically: true, encoding: .utf8)
        let binary = dir.appendingPathComponent("ring")
        // `Shot` reads into an `InkGrid` (ring-single's pixel logic): compiled beside it, as scripts/check-window.sh does.
        let ringSingle = Self.root.appendingPathComponent("scripts/window/RingSingleReading.swift")
        let build = Process()
        build.executableURL = URL(fileURLWithPath: "/usr/bin/nice")
        build.arguments = ["-n", "10", "/usr/bin/swiftc", "-O", "-o", binary.path, file.path, ringSingle.path]
        let errors = Pipe()
        build.standardError = errors
        try build.run(); build.waitUntilExit()
        let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        try #require(build.terminationStatus == 0, "the script's comparison did not compile: \(message)")
        let go = Process(), out = Pipe()
        go.executableURL = binary
        go.standardOutput = out
        try go.run(); go.waitUntilExit()
        return (String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "").split(separator: "\n").map(String.init)
    }

    /// A 200 by 100 pt capture at scale 2 on a white card; `ring` paints a 2 pt border (the focus colour or a faint one) on the
    /// frame (20, 20, 100 x 40) of the control, `inset` pt inside it (a row's ring) or negative outside it (a capsule's).
    private static let driver = """
    func shot(ring: (r: UInt8, g: UInt8, b: UInt8)?, inset: Int) -> Shot {
        let w = 400, h = 200
        var px = [UInt8](repeating: 255, count: w * h * 4)
        if let ring {
            let (x0, y0, x1, y1) = (40 + inset * 2, 40 + inset * 2, 240 - inset * 2, 120 - inset * 2)
            for y in y0..<y1 { for x in x0..<x1 where x < x0 + 4 || x >= x1 - 4 || y < y0 + 4 || y >= y1 - 4 {
                let i = (y * w + x) * 4
                px[i] = ring.r; px[i + 1] = ring.g; px[i + 2] = ring.b
            } }
        }
        return Shot(width: w, height: h, rgba: px, scale: 2, origin: .zero)
    }
    let frame = CGRect(x: 20, y: 20, width: 100, height: 40)
    func line(_ tag: String, _ r: RingReading) { print("\\(tag) \\(r.changed) \\(r.expected) \\(r.contrast)") }
    let none = shot(ring: nil, inside: 0)
    """.replacingOccurrences(of: "inside: 0", with: "inset: 0")

    @Test func aRingOfTwoPointsInTheFocusColourReadsAsDrawnInsideAndOutside() throws {
        let lines = try run(Self.driver + """

        line("inside", ringReading(before: none, after: shot(ring: (0x7A, 0x4E, 0x2B), inset: 1), rect: frame))
        line("outside", ringReading(before: none, after: shot(ring: (0x7A, 0x4E, 0x2B), inset: -3), rect: frame))
        """)
        for line in lines {
            let f = line.split(separator: " ")
            let changed = Int(f[1])!, expected = Int(f[2])!, contrast = Double(f[3])!
            #expect(changed >= expected / 2, "\(line): a drawn ring changes about a 2 pt ring of pixels")
            #expect(contrast >= 3, "\(line): the focus colour on white is 3:1 or more")
        }
        #expect(lines.count == 2)
    }

    @Test func noRingChangesNoPixelAndAFaintOneIsNotThreeToOne() throws {
        let lines = try run(Self.driver + """

        line("none", ringReading(before: none, after: shot(ring: nil, inset: 0), rect: frame))
        line("faint", ringReading(before: none, after: shot(ring: (0xD8, 0xD8, 0xD8), inset: 1), rect: frame))
        """)
        let none = lines[0].split(separator: " "), faint = lines[1].split(separator: " ")
        #expect(Int(none[1]) == 0, "no ring: no pixel changes, which is what the check fails on")
        #expect(Int(faint[1])! > 0 && Double(faint[3])! < 3, "a grey ring changes pixels but is under 3:1: \(lines[1])")
    }

    @Test func theCheckRunsInLightAndDarkOnARowAndAPrimaryButton() throws {
        let script = try String(contentsOf: Self.root.appendingPathComponent("scripts/check-window.sh"), encoding: .utf8)
        for scene in ["components", "sidebar-a"] {
            let from = try #require(script.range(of: "scene \(scene)\n"))
            let block = String(script[from.lowerBound...].prefix(while: { _ in true }).prefix(900))
            #expect(block.contains("run light ring --appearance light"), "\(scene): ring in light")
            #expect(block.contains("run dark ring --appearance dark"), "\(scene): ring in dark")
        }
        let check = try String(contentsOf: Self.root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        #expect(check.contains(#"RingSpec(before: "queue-3", target: "Save")"#), "a Primary button")
        #expect(check.contains(#"RingSpec(before: "Search", target: "Home")"#), "a sidebar row")
        #expect(check.contains("t.press(48)"), "a real Tab key, not AXFocused, moves focus onto the target")
    }

    // MARK: Run 8 of v0.4.0 (511 PASS, 1 FAIL, 16 check lines gone)

    private func runBound(_ driver: String) throws -> [String] {
        let source = try String(contentsOf: Self.root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        let bound = try slice(source, from: "func insideVertically(", to: "// MARK: Entry")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bound-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("main.swift")
        try ("import Foundation\nimport CoreGraphics\n" + bound + driver).write(to: file, atomically: true, encoding: .utf8)
        let binary = dir.appendingPathComponent("bound")
        let build = Process()
        build.executableURL = URL(fileURLWithPath: "/usr/bin/nice")
        build.arguments = ["-n", "10", "/usr/bin/swiftc", "-O", "-o", binary.path, file.path]
        try build.run(); build.waitUntilExit()
        try #require(build.terminationStatus == 0, "the script's bound did not compile")
        let go = Process(), out = Pipe()
        go.executableURL = binary
        go.standardOutput = out
        try go.run(); go.waitUntilExit()
        return (String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "").split(separator: "\n").map(String.init)
    }

    /// The window is 48 to 756. A row whose bottom is 756 is inside; one point past it is not; half a point is rounding.
    @Test func aRowWhoseBottomIsTheWindowBottomIsInsideAndOnePointPastItIsNot() throws {
        let lines = try runBound("""

        let window = CGRect(x: 200, y: 48, width: 256, height: 708)
        func row(_ minY: CGFloat, _ maxY: CGFloat) -> CGRect { CGRect(x: 208, y: minY, width: 240, height: maxY - minY) }
        print("flush", insideVertically(row(724, 756), window: window))
        print("past1", insideVertically(row(725, 757), window: window))
        print("half", insideVertically(row(724.5, 756.5), window: window))
        print("above", insideVertically(row(47, 79), window: window))
        print("below", insideVertically(row(978, 1010), window: window))
        print("handle", insideVertically(CGRect(x: 452, y: 76, width: 4, height: 680), window: window))
        """)
        #expect(lines == ["flush true", "past1 false", "half true", "above false", "below false", "handle true"], "\(lines)")
    }

    /// The width handle is a Tab stop on purpose (a keyboard splitter: a name, a spoken value, arrow keys), so it stays in the walk;
    /// it is not a row of the scrolling list and is not measured against the window.
    @Test func theWidthHandleStaysATabStopAndIsNotMeasuredAsAScrolledRow() throws {
        let check = try String(contentsOf: Self.root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        #expect(check.contains("stop != lastStopLabel"), "the last stop (the handle) is not measured as a scrolled row")
        #expect(check.contains("insideVertically(held.frame, window: win)"))
        #expect(check.contains("\\(frameText(held.frame))"), "a failure prints the whole frame, x and width too")
        let divider = try String(contentsOf: Self.root.appendingPathComponent("Sources/Glamor/macOS/SplitDivider.swift"), encoding: .utf8)
        #expect(divider.contains("keyDelta") && divider.contains("accessibilityValue"), "the handle is a keyboard splitter with a value")
        #expect(check.contains("the divider follows the footer"), "the walk still expects the handle as the last stop")
    }

    /// Run 8: the marks pixel mode printed no check line (it read the frames again inside its loop and got none), and the dark marks
    /// run never saw a window; neither showed as a FAIL, so 16 lines were gone with the count 511 not saying why.
    @Test func aModeThatChecksNothingAndALaunchThatFailsAreFailLines() throws {
        let check = try String(contentsOf: Self.root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        let marks = try slice(check, from: "func marksPixels(", to: "// MARK: Focus ring")
        #expect(!marks.contains("zip(markFrames("), "the frames are read once, before the capture, not again in the loop")
        #expect(marks.contains("frames.allSatisfy"), "a mark not found twice is a FAIL")
        let script = try String(contentsOf: Self.root.appendingPathComponent("scripts/check-window.sh"), encoding: .utf8)
        #expect(script.contains("for attempt in 1 2"), "the window gets a second launch")
        #expect(script.contains("did not appear in 2 launches\tappears\tFAIL") || script.contains("did not appear in 2 launches"), "a launch that fails twice is a CHECK FAIL line")
        #expect(script.contains("printed no CHECK and no UNPROVEN line"), "a mode that prints no check line fails")
    }

    /// v0.5.0, first run: the app that ran the script had no Accessibility permission, so no gallery window could be read in any
    /// of the 36 runs (the window was on screen, its accessibility tree empty), and the script spent
    /// 36 minutes printing 36 setup FAIL lines while checking nothing. A missing first window now stops the run at once.
    @Test func noFirstWindowStopsTheRunWithNothingChecked() throws {
        let script = try String(contentsOf: Self.root.appendingPathComponent("scripts/check-window.sh"), encoding: .utf8)
        let missing = try slice(script, from: "if [ -z \"$PID\" ]; then", to: "did not appear in 2 launches")
        #expect(missing.contains("if [ \"$shown\" -eq 0 ]"), "a missing window before any window appeared is handled apart")
        #expect(missing.contains("exit 2"), "it stops with exit 2: the run could not check anything")
        #expect(script.contains("\nshown=0\n"), "no window has appeared when the run starts")
        let set = try #require(script.range(of: "    shown=1\n"), "a window that appeared marks the screen as usable")
        let gate = try #require(script.range(of: "if [ \"$shown\" -eq 0 ]"))
        #expect(gate.upperBound < set.lowerBound, "the screen is marked usable only after the missing-window check")
        let check = try String(contentsOf: Self.root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        let probe = try slice(check, from: "args[1] == \"trusted\"", to: "exit(2)")
        #expect(probe.contains("AXIsProcessTrusted()"), "the probe reports a missing Accessibility permission")
        #expect(probe.contains("CGPreflightScreenCaptureAccess()"), "the probe reports a missing Screen Recording permission")
        let trusted = try #require(script.range(of: "\"$CHECK\" trusted || exit 2"), "the script asks for the permissions before any launch")
        let firstRun = try #require(script.range(of: "\nrun "), "the run lines follow")
        #expect(trusted.upperBound < firstRun.lowerBound, "the permission check comes before the first launch")
    }
}
#endif
