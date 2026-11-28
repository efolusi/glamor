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
        let build = Process()
        build.executableURL = URL(fileURLWithPath: "/usr/bin/nice")
        build.arguments = ["-n", "10", "/usr/bin/swiftc", "-O", "-o", binary.path, file.path]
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
}
#endif
