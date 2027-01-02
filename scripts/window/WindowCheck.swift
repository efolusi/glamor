// Checks of the running GlamorGallery window, driven by scripts/check-window.sh.
//
// Each takes an optional last argument, the scene the gallery was started with (`GlamorGallery --scene <name>`,
// default `components`). A scene has its own list of controls and its own modes: see `scenes` below.
//
//   windowcheck pixels <pid> <theme> <out-dir>    pixel contrast and the label-to-icon gap, from a capture of that window only
//   windowcheck strings <pid> <theme> <out-dir>   VoiceOver strings and AXPress activation, from the accessibility tree;
//                                                 after the presses: the theme switch's new name, the clear button after
//                                                 typing with key events, the unlabelled spinner's name (AXBusyIndicator)
//   windowcheck sheet <pid> <theme> <out-dir>     the title of the sheet the gallery opens with --open-sheet, read as a heading
//   windowcheck keys <pid> <theme> <out-dir>      Tab order, Space and Return
//   windowcheck picture <pid> <theme> <out-dir>   a picture of the window's content, compared with the stored baseline;
//                                                 GLAMOR_WINDOW_RECORD=1 writes the baseline instead of comparing
//   windowcheck ready <pid> [scene]               exits 0 once the window is on screen with its controls
//
// Every line it prints starts with CHECK, NOTE or UNPROVEN. A CHECK line ends in PASS or FAIL; any FAIL
// makes the exit status 1. UNPROVEN means the system would not let the check run without changing a setting
// this script never touches. Needs the Accessibility and Screen Recording permissions of the calling app.
import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import ImageIO

var failures = 0
var log: [String] = []

func emit(_ line: String) {
    print(line)
    log.append(line)
}

func check(_ id: String, _ theme: String, _ what: String, _ value: String, _ need: String, _ ok: Bool) {
    if !ok { failures += 1 }
    emit("CHECK\t\(id)\t\(theme)\t\(what)\t\(value)\t\(need)\t\(ok ? "PASS" : "FAIL")")
}

func note(_ id: String, _ theme: String, _ text: String) { emit("NOTE\t\(id)\t\(theme)\t\(text)") }
func unproven(_ id: String, _ theme: String, _ text: String) { emit("UNPROVEN\t\(id)\t\(theme)\t\(text)") }

// MARK: Accessibility tree

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}

func text(_ e: AXUIElement, _ name: String) -> String { attr(e, name) as? String ?? "" }

func axFrame(_ e: AXUIElement) -> CGRect? {
    guard let p = attr(e, "AXPosition"), let s = attr(e, "AXSize") else { return nil }
    var pt = CGPoint.zero, sz = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &pt)
    AXValueGetValue(s as! AXValue, .cgSize, &sz)
    return CGRect(origin: pt, size: sz)
}

/// The element and everything below it. The tree is read once per element (a repeated element is skipped) and to a
/// fixed depth, so a cycle in the accessibility tree ends the walk instead of overflowing the stack.
func descendants(_ e: AXUIElement) -> [AXUIElement] {
    var out: [AXUIElement] = []
    func walk(_ el: AXUIElement, _ depth: Int) {
        guard depth < 60, !out.contains(where: { CFEqual($0, el) }) else { return }
        out.append(el)
        for child in (attr(el, "AXChildren") as? [AXUIElement]) ?? [] { walk(child, depth + 1) }
    }
    walk(e, 0)
    return out
}

/// The window's whole tree, one row per element: depth, role, subrole, role description, what VoiceOver reads, AXValue, frame.
func treeLines(_ window: AXUIElement) -> [String] {
    var out: [String] = []
    var seen: [AXUIElement] = []
    func walk(_ el: AXUIElement, _ depth: Int) {
        guard depth < 60, !seen.contains(where: { CFEqual($0, el) }) else { return }
        seen.append(el)
        let c = Control(element: el)
        let f = c.frame
        out.append("\(depth)\t\(c.role)\t\(c.subrole)\t\(c.roleDescription)\t\(spokenName(el))\t\(String(c.value.prefix(60)))\t\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))")
        for child in (attr(el, "AXChildren") as? [AXUIElement]) ?? [] { walk(child, depth + 1) }
    }
    walk(window, 0)
    return out
}

/// What a window holds, for the line that says something was not found: the count of each role, then every element that reads
/// words, by role and words (at most 40).
func roleCensus(_ t: Target) -> String {
    let all = descendants(t.window)
    var counts: [String: Int] = [:]
    for e in all { counts[text(e, "AXRole"), default: 0] += 1 }
    let roles = counts.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
    let words = t.spoken.prefix(40).map { "\($0.role) \"\($0.name)\"" }.joined(separator: ", ")
    return "\(all.count) elements (\(roles)); reading words: \(words.isEmpty ? "none" : words)"
}

/// An element named for a line of the log: its role, subrole and the words it reads.
func holder(_ c: Control) -> String {
    "\(c.role)\(c.subrole.isEmpty ? "" : "/\(c.subrole)") \"\(c.name.isEmpty ? spokenName(c.element) : c.name)\""
}

struct Control {
    let element: AXUIElement
    var role: String { text(element, "AXRole") }
    var subrole: String { text(element, "AXSubrole") }
    var roleDescription: String { text(element, "AXRoleDescription") }
    var description: String { text(element, "AXDescription") }
    var title: String { text(element, "AXTitle") }
    var help: String { text(element, "AXHelp") }
    /// AXValue as text. A switch reads "1" (on) or "0" (off): seen in run 3 of v0.4.0.
    var value: String { attr(element, "AXValue").map { "\($0)" } ?? "" }
    var placeholder: String { text(element, "AXPlaceholderValue") }
    var selected: Bool { (attr(element, "AXSelected") as? Bool) == true }
    var enabled: Bool { (attr(element, "AXEnabled") as? Bool) != false }
    var frame: CGRect { axFrame(element) ?? .zero }
    /// A switch or a checkbox by what the tree says: an AXCheckBox, or any element with subrole AXToggle (run 3 read the switch as
    /// role AXCheckBox, subrole AXToggle, role description "toggle button"). A control named like the switch is listed in any case.
    var isSwitchLike: Bool { role == "AXCheckBox" || subrole == "AXToggle" }
    /// What VoiceOver reads first: the description, else the title, else a text field's placeholder.
    var name: String { [description, title, placeholder].first { !$0.isEmpty } ?? "" }
    var nameSource: String {
        if !description.isEmpty { return "AXDescription" }
        if !title.isEmpty { return "AXTitle" }
        return placeholder.isEmpty ? "none" : "AXPlaceholderValue"
    }
}

struct Target {
    let pid: pid_t
    let theme: String
    let out: URL
    let scene: SceneSpec
    let app: AXUIElement
    let window: AXUIElement

    init(pid: pid_t, theme: String, out: URL, scene: SceneSpec) {
        self.pid = pid
        self.theme = theme
        self.out = out
        self.scene = scene
        app = AXUIElementCreateApplication(pid)
        guard let w = (attr(app, "AXWindows") as? [AXUIElement])?.first else {
            FileHandle.standardError.write(Data("no window for pid \(pid)\n".utf8))
            exit(2)
        }
        window = w
    }

    var controls: [Control] {
        descendants(window).map(Control.init).filter {
            (["AXButton", "AXMenuButton", "AXTextField"].contains($0.role) && $0.subrole.isEmpty)
                || $0.isSwitchLike
                // The switch is also found by its name, whatever its role (a wrong role then fails the role line by name, instead
                // of the switch being "not in the accessibility tree"). The card's own title text carries the same words.
                || ($0.name == switchName && $0.role != "AXStaticText")
        }
    }

    /// Every element that reads something, in any role, by role and spoken string (a mark's "Pro", a section's label, a switch).
    var spoken: [(role: String, name: String)] {
        descendants(window).map { (text($0, "AXRole"), spokenName($0)) }.filter { !$0.1.isEmpty }
    }

    /// What a popover (the profile menu) holds, by role and spoken name; empty when none is open. The popover is a window of
    /// its own, so it is looked for under the application, not only under the gallery's window.
    var popoverChildren: [(role: String, name: String)] {
        descendants(app).filter { text($0, "AXRole") == "AXPopover" }
            .flatMap { descendants($0).dropFirst() }
            .map { (text($0, "AXRole"), spokenName($0)) }
    }

    /// A control by any of the strings it carries: VoiceOver may read the description or the title.
    func control(_ name: String) -> Control? {
        controls.first { $0.name == name } ?? controls.first { $0.description == name || $0.title == name }
    }
    var windowTitle: String { text(window, "AXTitle") }
    var focused: Control? { (attr(app, "AXFocusedUIElement")).map { Control(element: $0 as! AXUIElement) } }

    func focus(_ c: Control) -> Bool {
        AXUIElementSetAttributeValue(c.element, "AXFocused" as CFString, kCFBooleanTrue)
        usleep(250_000)
        guard let f = attr(app, "AXFocusedUIElement") else { return false }
        // The tree may hand back a fresh element for the row that holds focus: the same words are the same row.
        return CFEqual(f, c.element) || (!c.name.isEmpty && Control(element: f as! AXUIElement).name == c.name)
    }

    func press(_ code: CGKeyCode, shift: Bool = false) {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
            if shift { e.flags = .maskShift }
            e.postToPid(pid)
            usleep(40_000)
        }
        usleep(350_000)
    }

    /// Types the letters w, e and b with real key events (the same path as press), each carrying its character, so
    /// the focused text field receives them as typing and SwiftUI's text binding changes. The first run set
    /// AXValue instead and saw no clear button; this path was read from the live tree to show it.
    func type(_ letters: String) {
        let codes: [Character: CGKeyCode] = ["w": 13, "e": 14, "b": 11]
        for letter in letters {
            guard let code = codes[letter] else { continue }
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
                var unit = Array(String(letter).utf16)
                e.keyboardSetUnicodeString(stringLength: unit.count, unicodeString: &unit)
                e.postToPid(pid)
                usleep(40_000)
            }
            usleep(250_000)
        }
    }
}

// MARK: Capture and pixels

struct Shot {
    let width: Int, height: Int
    let rgba: [UInt8]
    let scale: Double
    let origin: CGPoint   // the window's top-left, in screen points

    func px(_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double) {
        let x = min(max(x, 0), width - 1), y = min(max(y, 0), height - 1)
        let i = (y * width + x) * 4
        return (Double(rgba[i]) / 255, Double(rgba[i + 1]) / 255, Double(rgba[i + 2]) / 255)
    }

    /// The capture as `ring-single` reads it (RingSingleReading.swift).
    var grid: InkGrid { InkGrid(width: width, height: height, px: { px($0, $1) }) }

    /// A screen point (as the accessibility tree reports it) to a pixel of the capture.
    func pixel(_ p: CGPoint) -> (x: Int, y: Int) {
        (Int(((p.x - origin.x) * scale).rounded()), Int(((p.y - origin.y) * scale).rounded()))
    }
}

typealias RGB = (r: Double, g: Double, b: Double)

func lum(_ c: RGB) -> Double {
    func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
}

func ratio(_ a: RGB, _ b: RGB) -> Double {
    let (x, y) = (lum(a), lum(b))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}

func hex(_ c: RGB) -> String {
    String(format: "#%02X%02X%02X", Int((c.r * 255).rounded()), Int((c.g * 255).rounded()), Int((c.b * 255).rounded()))
}

/// Captures the one window by its id, never the screen, and reads it as sRGB.
func capture(_ t: Target, name: String) -> Shot {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    guard let w = list.first(where: { ($0[kCGWindowOwnerPID as String] as? Int32) == t.pid && ($0[kCGWindowLayer as String] as? Int) == 0 }),
          let number = w[kCGWindowNumber as String] as? Int,
          let bounds = (w[kCGWindowBounds as String] as? NSDictionary).flatMap({ CGRect(dictionaryRepresentation: $0) }) else {
        FileHandle.standardError.write(Data("window of pid \(t.pid) is not on screen\n".utf8))
        exit(2)
    }
    let file = t.out.appendingPathComponent("\(name).png")
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    p.arguments = ["-l", String(number), "-o", "-x", file.path]
    try? p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0, let src = CGImageSourceCreateWithURL(file as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        FileHandle.standardError.write(Data("screencapture failed (Screen Recording permission?)\n".utf8))
        exit(2)
    }
    let w8 = img.width, h8 = img.height
    var data = [UInt8](repeating: 0, count: w8 * h8 * 4)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    data.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: w8, height: h8, bitsPerComponent: 8, bytesPerRow: w8 * 4, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w8, height: h8))
    }
    return Shot(width: w8, height: h8, rgba: data, scale: Double(w8) / bounds.width, origin: bounds.origin)
}

struct InkReading { let ink: RGB; let ground: RGB; let typical: Double; let worst: Double }

/// The strongest ink in a region against the ground that fills most of it. `typical` is ink against the median
/// ground pixel. `worst` is ink against the weakest pixel within 12% of that ground (so a glass gradient counts,
/// anti-aliased ink does not).
func readInk(_ s: Shot, rect: CGRect) -> InkReading {
    let a = s.pixel(rect.origin), b = s.pixel(CGPoint(x: rect.maxX, y: rect.maxY))
    var all: [RGB] = []
    for y in a.y..<b.y { for x in a.x..<b.x { all.append(s.px(x, y)) } }
    let ground = all.sorted { lum($0) < lum($1) }[all.count / 2]
    let ink = all.max { ratio($0, ground) < ratio($1, ground) }!
    let top = ratio(ink, ground)
    let ground2 = all.filter { ratio($0, ground) < 1.12 }
    let worst = ground2.map { ratio(ink, $0) }.min() ?? top
    return InkReading(ink: ink, ground: ground, typical: top, worst: worst)
}

func f2(_ v: Double) -> String { String(format: "%.2f", v) }

/// The whole 32 pt box of a button. Its accessibility frame is usually that; a frame that is only the label (under 30 pt
/// high) is widened by the button's 12 pt side padding and made 32 high.
func wholeButton(_ c: Control) -> CGRect {
    c.frame.height >= 30 ? c.frame : CGRect(x: c.frame.minX - 12, y: c.frame.midY - 16, width: c.frame.width + 24, height: 32)
}

/// The distance between two colours, each channel 0 to 1.
func colorGap(_ a: RGB, _ b: RGB) -> Double {
    (pow(a.r - b.r, 2) + pow(a.g - b.g, 2) + pow(a.b - b.b, 2)).squareRoot()
}

/// A Button is a capsule: its corner radius is half its height, 16 pt at 32 pt. A point 3.5 pt in from a corner
/// of its box lies 1.7 pt outside the curve of a capsule and 1.6 pt inside a rectangle of radius 8, so the pixel there is
/// the ground around the button for a capsule and the button's fill for the old shape. The ground is read 8 pt outside
/// the corner, the fill 7 pt in from the left edge at mid height (before the label's 12 pt padding). When the fill and the
/// ground read within 0.03 of each other the line says UNPROVEN: it could not tell the two shapes apart.
func buttonShape(_ name: String, _ theme: String, _ shot: Shot, _ box: CGRect) {
    func at(_ p: CGPoint) -> RGB { let q = shot.pixel(p); return shot.px(q.x, q.y) }
    let corner = at(CGPoint(x: box.minX + 3.5, y: box.minY + 3.5))
    let ground = at(CGPoint(x: box.minX - 8, y: box.minY - 8))
    let fill = at(CGPoint(x: box.minX + 7, y: box.midY))
    let what = "\"\(name)\" corner pixel 3.5 pt in \(hex(corner)), ground \(hex(ground)), fill \(hex(fill))"
    guard colorGap(fill, ground) >= 0.03 else {
        unproven("button-shape", theme, what + ": the fill reads like the ground in this capture, so a capsule and a rectangle cannot be told apart here"); return
    }
    let nearGround = colorGap(corner, ground) < colorGap(corner, fill)
    check("button-shape", theme, what, nearGround ? "reads the ground (a capsule)" : "reads the fill (a rectangle)", "the ground: radius is half the height",
          nearGround)
}

/// The shortest distance between two frames in points: 0 when they touch or overlap.
func frameGap(_ a: CGRect, _ b: CGRect) -> Double {
    let dx = max(0, a.minX - b.maxX, b.minX - a.maxX)
    let dy = max(0, a.minY - b.maxY, b.minY - a.maxY)
    return Double((dx * dx + dy * dy).squareRoot())
}

// MARK: Modes

func pixelsMode(_ t: Target) {
    let theme = t.theme
    // The search field must not be focused: its edge is the unfocused one. Focus a menu button instead.
    if let more = t.controls.first(where: { $0.title.hasPrefix("More") || $0.description.hasPrefix("More") }) { _ = t.focus(more) }
    guard let field = t.controls.first(where: { $0.role == "AXTextField" }),
          let deploy = t.control("Deploy"), let daily = t.controls.first(where: { $0.title == "Daily" }),
          let host = descendants(t.window).first(where: { text($0, "AXSubrole") == "AXHostingView" }) else {
        let have = t.controls.map { "\($0.name) (\($0.role))" }.joined(separator: ", ")
        let hosting = descendants(t.window).contains { text($0, "AXSubrole") == "AXHostingView" }
        check("setup", theme, "gallery controls found", "missing; hosting view \(hosting ? "present" : "absent"), controls read: \(have.isEmpty ? "none" : have)", "a text field, Deploy, Daily, a hosting view", false); return
    }
    check("setup", theme, "search field is not focused when measured", (attr(field.element, "AXFocused") as? Bool) == true ? "focused" : "unfocused", "unfocused",
          (attr(field.element, "AXFocused") as? Bool) != true)
    let shot = capture(t, name: theme)
    note("shot", theme, "\(t.out.path)/\(theme).png, \(shot.width)x\(shot.height) px, scale \(f2(shot.scale))")

    // 1a. Search placeholder against the field ground (4.5:1).
    let hostFrame = axFrame(host) ?? .zero
    let bar = CGRect(x: hostFrame.minX + 24, y: field.frame.midY - 20, width: hostFrame.width - 48, height: 40)
    // The text field's accessibility frame starts at the magnifier: its box began on the icon, which is dark on the
    // field, so the line passed on the icon's ink while the placeholder drew in the system grey. The box starts after the
    // 16 pt icon and its 8 pt gap and reads the placeholder's words only.
    let ph = readInk(shot, rect: CGRect(x: field.frame.minX + 24, y: field.frame.minY - 2, width: 90, height: field.frame.height + 4))
    check("placeholder", theme, "search placeholder ink \(hex(ph.ink)) on field \(hex(ph.ground))", f2(ph.typical) + ":1", ">= 4.5:1", ph.typical >= 4.5)
    if ph.worst < 4.5 { note("placeholder", theme, "against the weakest ground pixel the ratio is \(f2(ph.worst)):1") }

    // 1b. Deploy label against its glass fill (4.5:1). The accessibility frame is the whole 32 pt button; a frame
    // that is only the label (16 pt high) is widened by the button's 12 pt side padding. The read sits 8 pt in from
    // the box: the button is a capsule, and its curve passes 0.44 pt inside a 5 pt inset at the corners, so the
    // ground and the rim were read as part of the fill; at 8 pt the nearest corner is 4.7 pt inside the curve.
    let deployBox = wholeButton(deploy)
    let dp = readInk(shot, rect: deployBox.insetBy(dx: 8, dy: 8))
    check("deploy-label", theme, "Deploy label ink \(hex(dp.ink)) on fill \(hex(dp.ground))", f2(dp.typical) + ":1", ">= 4.5:1", dp.typical >= 4.5)
    if dp.worst < 4.5 { note("deploy-label", theme, "against the weakest fill pixel the ratio is \(f2(dp.worst)):1") }

    // 1b2. A Button is a capsule: its corner radius is half its height. See `buttonShape`. Save and Deploy are read: their
    // copper fill differs from the ground. Cancel is a secondary button on a card fill that equals the window ground in the
    // capture (run 2: #FDFDFD, #FFFFFF, #FFFFFF in light, the same in dark), so its corner cannot tell a capsule from a
    // rectangle; it draws the same `G.controlShape` as the two that are read (WindowCheckReadingTests pins that).
    for name in ["Save", "Deploy"] {
        if let button = t.control(name) { buttonShape(name, theme, shot, wholeButton(button)) }
        else { check("button-shape", theme, "button \"\(name)\" found", "missing", "present", false) }
    }
    note("button-shape", theme, "\"Cancel\" corner not read: its card fill reads like the window ground in this capture, so the corner cannot tell a capsule from a rectangle; Cancel draws the same G.controlShape as \"Save\" and \"Deploy\", whose corners are read above")

    // 1c. Unfocused search field edge against the surface around it (3:1): top, left and right edges
    // (the bottom edge sits in the glass's own shadow, so it is reported but does not decide).
    typealias Edge = (name: String, ratio: Double, edge: RGB, surround: RGB, decides: Bool)
    func edge(_ name: String, decides: Bool, along: (Int) -> (x: Int, y: Int), outward: Int, at: Int) -> Edge {
        let outside = along(at - outward * Int((7 * shot.scale).rounded()))
        let surround = shot.px(outside.x, outside.y)
        var best: (ratio: Double, color: RGB) = (0, surround)
        let reach = Int((4 * shot.scale).rounded())
        for d in -reach...reach {
            let p = along(at + d), c = shot.px(p.x, p.y)
            let r = ratio(c, surround)
            if r > best.ratio { best = (r, c) }
        }
        return (name, best.ratio, best.color, surround, decides)
    }
    let topLeft = shot.pixel(CGPoint(x: bar.minX, y: bar.minY)), bottomRight = shot.pixel(CGPoint(x: bar.maxX, y: bar.maxY))
    let midX = (topLeft.x + bottomRight.x) / 2, midY = (topLeft.y + bottomRight.y) / 2
    let sides: [Edge] = [
        edge("top", decides: true, along: { (midX, $0) }, outward: 1, at: topLeft.y),
        edge("left", decides: true, along: { ($0, midY) }, outward: 1, at: topLeft.x),
        edge("right", decides: true, along: { ($0, midY) }, outward: -1, at: bottomRight.x),
        edge("bottom", decides: false, along: { (midX, $0) }, outward: -1, at: bottomRight.y),
    ]
    for (name, r, edgeColor, surround, decides) in sides.map({ ($0.name, $0.ratio, $0.edge, $0.surround, $0.decides) }) {
        let what = "unfocused search edge (\(name)) \(hex(edgeColor)) vs surround \(hex(surround))"
        if decides { check("search-edge", theme, what, f2(r) + ":1", ">= 3:1", r >= 3) } else { note("search-edge", theme, what + ": \(f2(r)):1") }
    }

    // 2. Label-to-icon gap on the Daily menu button, ink to ink, in pixels (8 pt times the backing scale).
    let region = CGRect(x: daily.frame.minX - 3, y: daily.frame.minY - 3, width: daily.frame.width + 6, height: daily.frame.height + 6)
    let a = shot.pixel(region.origin), b = shot.pixel(CGPoint(x: region.maxX, y: region.maxY))
    var cells: [RGB] = []
    for y in a.y..<b.y { for x in a.x..<b.x { cells.append(shot.px(x, y)) } }
    let ground = cells.sorted { lum($0) < lum($1) }[cells.count / 2]
    let top = cells.map { ratio($0, ground) }.max() ?? 1
    func isInk(_ x: Int, _ y: Int) -> Bool { ratio(shot.px(x, y), ground) > 1 + (top - 1) * 0.35 }
    var runs: [(start: Int, end: Int, top: Int, bottom: Int)] = []
    for x in a.x..<b.x {
        let rows = (a.y..<b.y).filter { isInk(x, $0) }
        guard let first = rows.first, let last = rows.last else { continue }
        if let r = runs.last, r.end == x - 1 { runs[runs.count - 1] = (r.start, x, min(r.top, first), max(r.bottom, last)) } else { runs.append((x, x, first, last)) }
    }
    let pt = 8.0 * shot.scale
    // The chevron is the one run wider than it is tall; the gap is between it and the next run (the word).
    if let ci = runs.firstIndex(where: { ($0.end - $0.start + 1) > ($0.bottom - $0.top + 1) }) {
        let neighbour = ci == 0 ? ci + 1 : ci - 1
        let gap = ci == 0 ? runs[neighbour].start - runs[ci].end - 1 : runs[ci].start - runs[neighbour].end - 1
        let side = ci == 0 ? "chevron first" : "chevron last"
        check("label-icon-gap", theme, "Daily menu button draws the chevron after the word", side, "chevron last", ci == runs.count - 1)
        // Ink to ink is the layout gap plus the side bearings of the chevron and the letter (about 1 pt each).
        check("label-icon-gap", theme, "Daily menu button, ink gap between label and chevron (\(side), \(runs.count) ink runs)", "\(gap) px = \(f2(Double(gap) / shot.scale)) pt",
              "8 pt = \(Int(pt)) px, bearings allow up to +\(Int((3 * shot.scale).rounded())) px", Double(gap) >= pt - 1 && Double(gap) <= pt + 3 * shot.scale)
    } else {
        check("label-icon-gap", theme, "Daily menu button chevron found", "\(runs.count) runs, none wider than tall", "one chevron", false)
    }

    switchTint(t, shot)
}

/// The ToggleCard's switch is on at launch and drawn in `accentEdge`; its track must stand 3:1 off the card
/// it sits on. The track is the flat colour that fills most of the switch's frame, so it is the most common colour there
/// that is not the card (the knob and the edge are smaller, a glass sheen is not flat). The card ground is read 6 pt to
/// the left of the frame, inside the card's padding.
/// UNPROVEN: that the flat track is the most common non-card colour, and that 6 pt left of the frame is card ground, are
/// guesses; not yet seen on this macOS, proven by a window run on a Mac (a reading it cannot make ends UNPROVEN).
func switchTint(_ t: Target, _ shot: Shot) {
    let theme = t.theme
    guard let sw = t.control(switchName) else { check("switch-tint", theme, "switch found", "missing", "present", false); return }
    let f = sw.frame
    let ground = shot.px(shot.pixel(CGPoint(x: f.minX - 6, y: f.midY)).x, shot.pixel(CGPoint(x: f.minX - 6, y: f.midY)).y)
    let a = shot.pixel(f.origin), b = shot.pixel(CGPoint(x: f.maxX, y: f.maxY))
    var counts: [String: (n: Int, color: RGB)] = [:]
    for y in a.y..<b.y { for x in a.x..<b.x {
        let c = shot.px(x, y)
        guard ratio(c, ground) > 1.15 else { continue }
        let key = hex(c)
        counts[key] = ((counts[key]?.n ?? 0) + 1, c)
    } }
    guard let track = counts.values.max(by: { $0.n < $1.n }) else {
        unproven("switch-tint", theme, "no pixel in the switch's frame \(Int(f.width))x\(Int(f.height)) pt differs from the card, so the track could not be read"); return
    }
    let r = ratio(track.color, ground)
    check("switch-tint", theme, "switch-on track \(hex(track.color)) on card \(hex(ground))", f2(r) + ":1", ">= 3:1", r >= 3)
}

/// One control a scene must show. `value` is what AXValue reads before anything is pressed (a switch: "1" for on).
struct Expected {
    let name: String
    let role: String
    /// The subrole the tree must read too, when the role alone does not say it (the switch is an AXCheckBox with subrole AXToggle); nil asks for none.
    var subrole: String? = nil
    let selected: Bool
    let pressEvent: String?
    var value: String? = nil
    /// A row with no explicit `help`: its tooltip must not become a second, spoken name (AXHelp stays empty).
    var hasNoHelp = false
    /// The switch of a ToggleCard: `target-row` measures its card row (title, help line and switch). Only that entry sets it,
    /// so a bare Switch (no card, no help line) is never read as the card row (run 3 of v0.6.1).
    var cardRow = false
}

/// What one gallery scene (`GlamorGallery --scene <name>`) must show, and the checks that belong to it alone.
/// `expected` is the reading order of its controls: the Tab-order walk, the names and the presses all read it.
/// A mode a scene has no function for is not run: the script says so and stops with status 2.
struct SceneSpec {
    let name: String
    /// Buttons in the tree before `ready` says the window is up.
    let readyButtons: Int
    /// Static texts in the tree before `ready` says the window is up: a scene with no control (the marks) is otherwise "up" at once,
    /// before SwiftUI has put its words in the tree.
    let readyTexts: Int
    let expected: [Expected]
    let pixels: ((Target) -> Void)?
    /// Names that only appear after the presses of `strings`.
    let afterActions: ((Target) -> Void)?
    let sheet: ((Target) -> Void)?
    /// Checks only this scene needs, run at the end of `keys` (a header folded with Space, a row scrolled into view).
    var keys: ((Target) -> Void)? = nil
    /// Print the window's whole accessibility tree (TREE lines) at the start of `strings`: one more run then shows what a role-based lookup missed.
    var dumpsTree: Bool = false
    /// The words of an element that is the last Tab stop of the scene and is not a listed control (its role is AXUnknown): the
    /// sidebar's divider. It is looked up in any role, by what it reads, and expected after the listed controls.
    var lastStop: String? = nil
    /// The row `keys` puts keyboard focus on before any key is sent, so the Tab walk and the Space lines start from a defined stop.
    var startsOn: String? = nil
    /// The scene scrolls: Tab must bring every stop it reaches into the window (run 6 of v0.4.0: the last row took focus at y 978 in a
    /// window that ends at 756). The walk measures each named stop against the window frame.
    var revealsFocus: Bool = false
    /// The control the `ring` mode reads the focus ring on: focus is put on `before`, one real Tab moves it to `target`.
    var ring: RingSpec? = nil
    /// Every focusable part of the scene, by its spoken name, with the shape its one ring may take (`ring-single`, glamor#194).
    var rings: [RingShape] = []
    /// The `picture` mode: the scene's content size in points (the window is that plus its title bar) and the controls whose
    /// boxes must hold drawing in the picture, each by how it is found in the accessibility tree.
    var picture: PictureSpec? = nil
}

struct PictureSpec {
    let content: CGSize
    let controls: [(name: String, find: (Target) -> CGRect?)]
}

/// The `ring` mode's pair: `target` is the next Tab stop after `before`, and both are listed controls of the scene.
struct RingSpec {
    let before: String
    let target: String
}

/// G.focus (tokens.json focus-ring-color) in each theme. The script is compiled by itself, so it keeps its own copy;
/// WindowCheckRingSingleTests pins it to the token.
let focusInk: [String: RGB] = ["light": (0.4784, 0.3059, 0.1686), "dark": (0.8588, 0.6471, 0.5098)]

/// The ring colour of this launch: the gallery's own (GLAMOR_FOCUS_INK, #RRGGBB, its accent theme in this mode), else
/// G.focus for the mode's light or dark. A mode name such as "dark-increased" reads as dark.
func focusInk(for theme: String) -> RGB? {
    if let hex = ProcessInfo.processInfo.environment["GLAMOR_FOCUS_INK"], let c = rgb(hex: hex) { return c }
    return focusInk[theme.hasPrefix("dark") ? "dark" : "light"]
}

func rgb(hex: String) -> RGB? {
    let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
    guard h.count == 6, h.allSatisfy(\.isHexDigit), let v = UInt32(h, radix: 16) else { return nil }
    return (Double(v >> 16 & 0xFF) / 255, Double(v >> 8 & 0xFF) / 255, Double(v & 0xFF) / 255)
}

/// The copper accent values (design-tokens: accent, hover, active, edge with its Increase contrast pair, text, subtle-fg,
/// focus ring), light and dark. A theme other than copper must draw none of them. Left out: the edge's light Increase
/// contrast value, sand 800, a neutral the gallery also draws as ink. WindowCheckRingSingleTests pins the list.
let copperInk: [(String, String)] = [
    ("accent.light", "#CD8F69"),
    ("accentHover.light", "#DBA582"),
    ("accentActive.light", "#BD805A"),
    ("accentEdge.light", "#A0693C"),
    ("accentEdge.dark", "#CD8F69"),
    ("accentEdge.increasedDark", "#EFCFAC"),
    ("accentText.light", "#925934"),
    ("accentText.dark", "#E7A780"),
    ("accentSubtleFg.light", "#5C3A1F"),
    ("accentSubtleFg.dark", "#EFCFAC"),
    ("focusRingColor.light", "#7A4E2B"),
    ("focusRingColor.dark", "#DBA582"),
]

/// deltaE OK (OKLab distance times 100) of two colours.
func deltaEOK(_ a: RGB, _ b: RGB) -> Double {
    func lab(_ c: RGB) -> (Double, Double, Double) {
        func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let (r, g, b) = (lin(c.r), lin(c.g), lin(c.b))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return (0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)
    }
    let (x, y) = (lab(a), lab(b))
    return 100 * ((x.0 - y.0) * (x.0 - y.0) + (x.1 - y.1) * (x.1 - y.1) + (x.2 - y.2) * (x.2 - y.2)).squareRoot()
}

/// The status colours and the card they sit on: (name, ink, card). A pill is its ink at 10% (16% with Increase contrast) on the card
/// with the ink's word on top, so every pixel of it, the word's soft edges too, lies on the line from the card to the ink. In dark the
/// line of danger passes within deltaE OK 3 of a copper value (#5B352D, the Denied pill), and warning's does in both themes.
/// WindowCheckRingSingleTests pins the list to the tokens.
let statusInk: [(String, String, String)] = [
    ("success600.light", "#1E6E32", "#FFFFFF"),
    ("success600.dark", "#5FB86E", "#26201B"),
    ("success600.increasedLight", "#1A6B2F", "#FFFFFF"),
    ("success600.increasedDark", "#5FB86E", "#26201B"),
    ("warning600.light", "#A84A00", "#FFFFFF"),
    ("warning600.dark", "#D9822B", "#26201B"),
    ("warning600.increasedLight", "#A24A07", "#FFFFFF"),
    ("warning600.increasedDark", "#DC8B3A", "#26201B"),
    ("danger600.light", "#C81E1E", "#FFFFFF"),
    ("danger600.dark", "#EB6E5C", "#26201B"),
    ("danger600.increasedLight", "#C41D1D", "#FFFFFF"),
    ("danger600.increasedDark", "#EC7C6D", "#26201B"),
]

/// 41 points on each of those lines.
let statusLines: [RGB] = statusInk.flatMap { _, ink, card -> [RGB] in
    guard let to = rgb(hex: ink), let from = rgb(hex: card) else { return [] }
    return (0...40).map { step in
        let t = Double(step) / 40
        return (from.r + (to.r - from.r) * t, from.g + (to.g - from.g) * t, from.b + (to.b - from.b) * t)
    }
}

/// The pixels of a picture within deltaE OK 3 of a copper value: how many, and the first one with its copper name. A pixel nearer
/// to a status colour than to the copper value is that status, not copper; a pixel that is the copper value is always counted.
func copperPixels(_ shot: Shot) -> (count: Int, sample: String) {
    let copper = copperInk.compactMap { name, hex in rgb(hex: hex).map { (name, $0) } }
    var count = 0, sample = ""
    for y in 0..<shot.height { for x in 0..<shot.width {
        let p = shot.px(x, y)
        guard let near = copper.map({ (name: $0.0, gap: deltaEOK(p, $0.1)) }).min(by: { $0.gap < $1.gap }), near.gap < 3 else { continue }
        if statusLines.contains(where: { deltaEOK(p, $0) < near.gap }) { continue }
        count += 1
        if sample.isEmpty { sample = "\(hex(p)) at \(x),\(y) px, near copper \(near.name)" }
    } }
    return (count, sample)
}

/// The switch of the components scene. Not translated: the script runs the gallery in English.
let switchName = "Send reports"
/// The bare Switch of the components scene (Switch.swift), beside the theme toggle.
let switchBareName = "Auto update"

let componentsControls: [Expected] = [
    Expected(name: "web-1", role: "AXButton", selected: false, pressEvent: "web-1"),
    Expected(name: "db-primary (selected)", role: "AXButton", selected: true, pressEvent: "db-primary"),
    Expected(name: "queue-3", role: "AXButton", selected: false, pressEvent: "queue-3"),
    Expected(name: "Save", role: "AXButton", selected: false, pressEvent: "Save"),
    Expected(name: "Cancel", role: "AXButton", selected: false, pressEvent: "Cancel"),
    Expected(name: "Daily", role: "AXMenuButton", selected: false, pressEvent: nil),
    Expected(name: "More for web-1", role: "AXMenuButton", selected: false, pressEvent: nil),
    Expected(name: "Deploy", role: "AXButton", selected: false, pressEvent: "Deploy"),
    Expected(name: "Day", role: "AXButton", selected: true, pressEvent: nil),
    Expected(name: "Week", role: "AXButton", selected: false, pressEvent: "segment 1"),
    Expected(name: "Month", role: "AXButton", selected: false, pressEvent: "segment 2"),
    Expected(name: "Switch to dark theme", role: "AXButton", selected: false, pressEvent: "theme dark"),
    // The bare Switch (Switch.swift): a Button whose accessibilityRepresentation is a Toggle, 28 by 28. Its subrole is not yet
    // read from a window; nil asks for none.
    Expected(name: switchBareName, role: "AXCheckBox", selected: false, pressEvent: "auto update true", value: "0"),
    Expected(name: "Search hosts", role: "AXTextField", selected: false, pressEvent: nil),
    // Read in run 3 of v0.4.0: role AXCheckBox, subrole AXToggle, role description "toggle button", AXValue "1", AXHelp the card's help line,
    // frame 32x18. The NOTE switch-ax prints the same on every run.
    Expected(name: switchName, role: "AXCheckBox", subrole: "AXToggle", selected: false, pressEvent: "switch false", value: "1", cardRow: true),
]

/// The sidebar-a scene: Home, four sections of places, Settings in the footer, in reading order.
/// Names are the gallery's English words and the CLI words; the script runs the gallery in English. A row's press event is
/// its place id (the name in lower case); the row that is chosen at launch has none, since pressing it changes nothing.
let sidebarASections: [(title: String, places: [String])] = [
    ("Targets", ["Host", "Database", "Cache", "Queue", "Storage", "Cluster", "Registry", "VPN", "Cloud"]),
    ("Across types", ["Copy", "Tunnel", "Sessions"]),
    ("Komando's own", ["Snippet", "Credential", "Group", "Policy"]),
    ("About komando", ["Audit", "Doctor", "Agent"]),
]
let sidebarAStart = "Host"
/// The divider on the sidebar's edge is an intended keyboard stop (`SplitDivider` is focusable; ← → size it). It is the last stop
/// of the sidebar, after the pinned footer and before the page it sizes. Its name is the library's English "Sidebar width".
let sidebarDividerName = "Sidebar width"
let sidebarACounts = ["Copy": "2 transfers running", "Doctor": "3 findings to review"]

func sidebarARow(_ name: String) -> Expected {
    Expected(name: name, role: "AXButton", selected: name == sidebarAStart, pressEvent: name == sidebarAStart ? nil : name.lowercased(),
             value: sidebarACounts[name], hasNoHelp: true)
}

let sidebarAControls: [Expected] = [
    Expected(name: "Hide sidebar", role: "AXButton", selected: false, pressEvent: "hide"),
    Expected(name: "Search", role: "AXButton", selected: false, pressEvent: "search"),
    sidebarARow("Home"),
] + sidebarASections.flatMap { section in
    // A header is folded and opened by the `afterActions` and `keys` checks, so the press loop does not touch it.
    [Expected(name: section.title, role: "AXButton", selected: false, pressEvent: nil, value: "expanded")] + section.places.map(sidebarARow)
} + [sidebarARow("Settings")]

/// The sidebar-b scene: the rail (Home, four sections, Settings), the avatar in its footer, then the column of the chosen
/// section (the search and its places), in reading order. Names are the gallery's English words. The rail's items carry no press
/// event: pressing one replaces the column's rows, so the area presses run last (`sidebarBAfterActions`), after the rows.
let sidebarBRailNames = ["Home", "Targets", "Across", "Own", "About", "Settings"]
let sidebarBStartArea = "Targets"
let profileName = "Alex Morgan"
let profileDetail = "Local · on this Mac"
let profileSpoken = "\(profileName), \(profileDetail)"

let sidebarBControls: [Expected] = sidebarBRailNames.map {
    Expected(name: $0, role: "AXButton", selected: $0 == sidebarBStartArea, pressEvent: nil, hasNoHelp: true)
} + [
    Expected(name: profileSpoken, role: "AXButton", selected: false, pressEvent: nil, hasNoHelp: true),
    Expected(name: "Search", role: "AXButton", selected: false, pressEvent: "search"),
] + sidebarASections[0].places.map(sidebarARow)

/// The profile scene: one button, the card. Its menu is a popover that only opens by a press or a key. The card's tooltip is on its
/// label, hidden from VoiceOver, so the button has no AXHelp (the name is not read a second time).
let profileControls: [Expected] = [Expected(name: profileSpoken, role: "AXButton", selected: false, pressEvent: nil, hasNoHelp: true)]

/// Where the four controls of the `appkit` scene are, by what the tree says (the same names the strings mode reads in English).
let appKitPicture = PictureSpec(content: CGSize(width: 460, height: 150), controls: [
    ("Deploy glass button", { $0.control("Deploy")?.frame }),
    // The segmented control is a group of one button per segment: its box is the three buttons together.
    ("segmented control", { t in
        let segments = t.controls.filter { ["Day", "Week", "Month"].contains($0.name) }.map(\.frame)
        return segments.count == 3 ? segments.dropFirst().reduce(segments[0]) { $0.union($1) } : nil
    }),
    ("theme switch", { t in t.controls.first { $0.name.localizedCaseInsensitiveContains("theme") }?.frame }),
    // The text field's own frame is the text area only: the bar is the window's content width less the scene's 24 pt padding, 40 pt high.
    ("search field", { t in
        guard let field = t.controls.first(where: { $0.role == "AXTextField" }),
              let host = descendants(t.window).first(where: { text($0, "AXSubrole") == "AXHostingView" }).flatMap(axFrame) else { return nil }
        return CGRect(x: host.minX + 24, y: field.frame.midY - 20, width: host.width - 48, height: 40)
    }),
])

/// The components scene's focusable parts: list rows (ring inside, radius 8), chips and buttons (capsule), the menus (capsule),
/// the segmented control (radius 6), the switch (capsule), the theme toggle (capsule) and the search field (its 12 box, 40 high:
/// 12 above and below the 16 high text frame, 36 before it (s12 padding, the 16 magnifier, labelIcon 8) and 12 after it).
let componentsRings: [RingShape] = [
    RingShape(name: "web-1", radius: 8, reach: 0), RingShape(name: "db-primary (selected)", radius: 8, reach: 0),
    RingShape(name: "queue-3"), RingShape(name: "Save"), RingShape(name: "Cancel"),
    RingShape(name: "Daily"), RingShape(name: "More for web-1"), RingShape(name: "Deploy"),
    RingShape(name: "Day", radius: 6), RingShape(name: "Week", radius: 6), RingShape(name: "Month", radius: 6),
    RingShape(name: switchName), RingShape(name: "Switch to dark theme"),
    // The bare Switch: its 28 by 28 line, the ring a capsule 4 outside the 28 by 16 track (radius 12 keeps it inside).
    RingShape(name: switchBareName, radius: 12),
    RingShape(name: "Search hosts", radius: 12, box: (top: 12, leading: 36, bottom: 12, trailing: 12)),
]

/// The sidebar's focusable parts: the search and hide buttons (capsule) and the places (ring inside, radius 8). The profile
/// card is not in this scene (its footer is Settings); it is drawn in sidebar-b and profile, which have no ring mode yet.
let sidebarARings: [RingShape] = [
    RingShape(name: "Search"), RingShape(name: "Hide sidebar"), RingShape(name: "Home", radius: 8, reach: 0),
]

let scenes: [String: SceneSpec] = [
    "components": SceneSpec(name: "components", readyButtons: 10, readyTexts: 0, expected: componentsControls,
                            pixels: pixelsMode, afterActions: afterActionStrings, sheet: sheetMode, dumpsTree: true,
                            ring: RingSpec(before: "queue-3", target: "Save"), rings: componentsRings),
    // The marks have no control: nothing to wait for but the window, and the strings and pixels read static texts.
    "marks": SceneSpec(name: "marks", readyButtons: 0, readyTexts: 4, expected: [],
                       pixels: marksPixels, afterActions: marksStrings, sheet: nil, dumpsTree: true),
    "sidebar-a": SceneSpec(name: "sidebar-a", readyButtons: 27, readyTexts: 0, expected: sidebarAControls,
                           pixels: sidebarAPixels, afterActions: sidebarAAfterActions, sheet: nil, keys: sidebarAKeys,
                           lastStop: sidebarDividerName, startsOn: "Home", revealsFocus: true,
                           ring: RingSpec(before: "Search", target: "Home"), rings: sidebarARings),
    "sidebar-b": SceneSpec(name: "sidebar-b", readyButtons: 17, readyTexts: 0, expected: sidebarBControls,
                           pixels: sidebarBPixels, afterActions: sidebarBAfterActions, sheet: nil, keys: sidebarBKeys),
    "profile": SceneSpec(name: "profile", readyButtons: 1, readyTexts: 0, expected: profileControls,
                         pixels: profilePixels, afterActions: profileAfterActions, sheet: nil, keys: profileKeys),
    // The verdict pills have no control either: the window's tree and spoken names only.
    "verdict": SceneSpec(name: "verdict", readyButtons: 0, readyTexts: 0, expected: [],
                         pixels: nil, afterActions: nil, sheet: nil, dumpsTree: true),
    // The fold chips have no control either: the window's tree and spoken names only.
    "fold": SceneSpec(name: "fold", readyButtons: 0, readyTexts: 4, expected: [],
                      pixels: nil, afterActions: foldStrings, sheet: nil, dumpsTree: true),
    // The detail panel: a heading, fields read as "label, value", and the Copy button, its one control.
    "detail": SceneSpec(name: "detail", readyButtons: 1, readyTexts: 0, expected: [],
                        pixels: nil, afterActions: detailStrings, sheet: nil, dumpsTree: true),
    // The table readout: the head's words and the scroll area's value say the same rows.
    "readout": SceneSpec(name: "readout", readyButtons: 3, readyTexts: 0, expected: [],
                         pixels: nil, afterActions: readoutStrings, sheet: nil, dumpsTree: true),
    // The connection page's parts: three places (one not built yet), the back link and the explain box's link.
    "connection": SceneSpec(name: "connection", readyButtons: 5, readyTexts: 0, expected: [],
                            pixels: nil, afterActions: connectionStrings, sheet: nil),
    // The live switches: no plain button, so the three quiet lines say the window is up.
    "live": SceneSpec(name: "live", readyButtons: 0, readyTexts: 3, expected: [],
                      pixels: nil, afterActions: liveStrings, sheet: nil),
    // The check list in its panel: two checks have a message to open.
    "checks": SceneSpec(name: "checks", readyButtons: 2, readyTexts: 0, expected: [],
                        pixels: nil, afterActions: checksStrings, sheet: nil),
    // The isometric scene: no control, so the six names under the pictures say the window is up.
    "isometric": SceneSpec(name: "isometric", readyButtons: 0, readyTexts: 6, expected: [],
                           pixels: nil, afterActions: isometricStrings, sheet: nil),
    // The four AppKit-drawn controls, held still for a picture. Only the picture mode runs on it.
    "appkit": SceneSpec(name: "appkit", readyButtons: 1, readyTexts: 0, expected: [],
                        pixels: nil, afterActions: nil, sheet: nil, picture: appKitPicture),
]

func stringsMode(_ t: Target) {
    let theme = t.theme
    emit("TABLE\tname\trole\troleDescription\tname from\tAXDescription\tAXTitle\tAXHelp\tselected\tframe (pt)")
    if t.scene.dumpsTree {
        // The whole tree, not only the controls the table's filter keeps: a role the check did not expect shows here.
        emit("TREE\tdepth\trole\tsubrole\troleDescription\tspoken\tAXValue\tframe (pt) x,y size")
        for line in treeLines(t.window) { emit("TREE\t\(line)") }
    }
    for c in t.controls {
        emit("TABLE\t\(c.name)\t\(c.role)\t\(c.roleDescription)\t\(c.nameSource)\t\(c.description)\t\(c.title)\t\(c.help)\t\(c.selected)\t\(Int(c.frame.width))x\(Int(c.frame.height))")
    }
    for e in t.scene.expected {
        guard let c = t.control(e.name) else {
            check("voiceover", theme, "control named \"\(e.name)\"", "not in the accessibility tree", "present", false); continue
        }
        check("voiceover", theme, "\"\(e.name)\": role \(e.role), selected \(e.selected), enabled",
              "\(c.role)\(c.subrole.isEmpty ? "" : "/\(c.subrole)") (\(c.roleDescription)), selected \(c.selected), enabled \(c.enabled), name from \(c.nameSource)",
              "\(e.role)\(e.subrole.map { "/\($0)" } ?? ""), selected \(e.selected), enabled true", c.role == e.role && (e.subrole == nil || c.subrole == e.subrole) && c.selected == e.selected && c.enabled)
        if c.role == "AXTextField" {
            let labelled = c.description == c.placeholder || c.title == c.placeholder
            check("voiceover", theme, "the text field is named by a label equal to its placeholder, not by the placeholder alone",
                  "AXDescription \"\(c.description)\", AXTitle \"\(c.title)\", placeholder \"\(c.placeholder)\"", "a label \"\(c.placeholder)\"", labelled)
        }
        if e.role == "AXCheckBox" {
            note("switch-ax", theme, "\"\(e.name)\" read as role \(c.role), subrole \"\(c.subrole)\", role description \"\(c.roleDescription)\", AXValue \"\(c.value)\", AXDescription \"\(c.description)\", AXTitle \"\(c.title)\", AXHelp \"\(c.help)\", frame \(Int(c.frame.minX)),\(Int(c.frame.minY)) \(Int(c.frame.width))x\(Int(c.frame.height)), window \(axFrame(t.window).map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" } ?? "?")")
        }
        if e.cardRow {
            // The card's row: the title, the help line and the switch together. ToggleCard draws no contentShape and no tap on its row,
            // so the pointer target is the switch alone (the spacing line below stands for it); the row is measured, not called the target.
            let texts = descendants(t.window).filter { text($0, "AXRole") == "AXStaticText" }
            let parts = [e.name, c.help].compactMap { words in texts.first { spokenName($0) == words } }.compactMap(axFrame) + [c.frame]
            let row = parts.dropFirst().reduce(parts[0]) { $0.union($1) }
            note("target-row", theme, "the pointer target is the switch alone, \(frameText(c.frame)) pt: ToggleCard draws no contentShape or tap on its row (WCAG 2.5.8 stands on the spacing line)")
            check("target-row", theme, "the card row (title, help line and switch together) frame", parts.count == 3 ? "\(f2(Double(row.width)))x\(f2(Double(row.height))) pt" : "title or help text not found in the tree (\(parts.count - 1) of 2)",
                  ">= 24 pt high", parts.count == 3 && row.height >= 24)
        }
        if let value = e.value {
            check("voiceover", theme, "\"\(e.name)\" reads its value before any press", "AXValue \"\(c.value)\"", "\"\(value)\"", c.value == value)
        }
        if e.hasNoHelp {
            check("voiceover", theme, "\"\(e.name)\" has no AXHelp (its name is not read a second time as help text)",
                  c.help.isEmpty ? "no AXHelp" : "AXHelp \"\(c.help)\"", "no AXHelp", c.help.isEmpty)
        }
        // One name: a title and a description that differ are two names for one control.
        let names = Set([c.title, c.description].filter { !$0.isEmpty })
        check("voiceover", theme, "\"\(e.name)\" has one name", "AXTitle \"\(c.title)\", AXDescription \"\(c.description)\"", "one", names.count <= 1)
    }
    for c in t.controls where c.name.isEmpty {
        check("voiceover", theme, "every control has a name", "an unnamed \(c.role)", "named", false)
    }
    // Target size in the tree (WCAG 2.5.8 AA: 24 x 24 pt). Frames are the tree's; a click was not simulated.
    for e in t.scene.expected where e.role != "AXTextField" {
        if let c = t.control(e.name) {
            // A switch is drawn small (controlSize .small). WCAG 2.5.8 lets a target under 24 x 24 pt stand when no other
            // target sits within 24 pt of it, so for a small one the size is a NOTE and the spacing is the CHECK. The gap
            // is frame to frame, a little stricter than the standard's 24 pt circle round the target's centre.
            if e.role == "AXCheckBox", c.frame.width < 24 || c.frame.height < 24 {
                note("target-size", theme, "\"\(e.name)\" accessibility frame \(f2(Double(c.frame.width)))x\(f2(Double(c.frame.height))) pt, under 24x24 pt: the spacing check below applies (WCAG 2.5.8)")
                let nearest = t.controls.filter { !CFEqual($0.element, c.element) }.map { frameGap(c.frame, $0.frame) }.min()
                check("target-spacing", theme, "\"\(e.name)\" to the nearest other target", nearest.map { "nearest target \(f2($0)) pt" } ?? "no other target",
                      ">= 24 pt (WCAG 2.5.8)", (nearest ?? .infinity) >= 24)
                continue
            }
            check("target-size", theme, "\"\(e.name)\" accessibility frame", "\(f2(Double(c.frame.width)))x\(f2(Double(c.frame.height))) pt", ">= 24x24 pt",
                  c.frame.width >= 24 && c.frame.height >= 24)
        }
    }
    // Activation by the accessibility action (what VoiceOver's "press" and Voice Control do).
    var lastCount = Int(t.windowTitle.split(separator: "|").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? "") ?? 0
    for e in t.scene.expected {
        guard let event = e.pressEvent, let c = t.control(e.name) else { continue }
        let r = AXUIElementPerformAction(c.element, "AXPress" as CFString)
        usleep(300_000)
        let parts = t.windowTitle.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        let count = Int(parts.last ?? "") ?? 0
        check("press", theme, "AXPress on \"\(e.name)\"", "window title now \"\(t.windowTitle)\"", "event \"\(event)\"", r == .success && count == lastCount + 1 && parts.contains(event))
        lastCount = count
    }
    t.scene.afterActions?(t)
}

/// Polls the tree until `done` holds or `seconds` pass: a control that a press or a keystroke adds or renames
/// shows up a moment later.
func waitUntil(_ seconds: Double, _ done: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
        if done() { return true }
        usleep(200_000)
    }
    return done()
}

/// What VoiceOver reads for any element, not only the controls: the description, else the title, else the text value.
func spokenName(_ e: AXUIElement) -> String {
    [text(e, "AXDescription"), text(e, "AXTitle"), text(e, "AXValue")].first { !$0.isEmpty } ?? ""
}

/// The names that only appear once something is done, proven after the presses of stringsMode.
func afterActionStrings(_ t: Target) {
    let theme = t.theme

    // The theme switch was pressed above ("Switch to dark theme"); it must now offer the way back.
    let back = waitUntil(3) { t.control("Switch to light theme") != nil }
    let themeNames = t.controls.map(\.name).filter { $0.contains("theme") }.joined(separator: ", ")
    check("voiceover", theme, "after the toggle the theme switch is named \"Switch to light theme\"",
          back ? "named" : "names now: \(themeNames)", "\"Switch to light theme\"", back)

    // Typing in the search field adds the clear button, and VoiceOver must read "Clear the search". The letters go in
    // as key events to the focused field: typing is what drives SwiftUI's text binding.
    guard let field = t.control("Search hosts") else {
        check("voiceover", theme, "search field found to type into", "missing; controls read: \(t.controls.map(\.name).joined(separator: ", "))", "present", false); return
    }
    let focusTaken = t.focus(field)
    t.type("web")
    let clear = waitUntil(3) { t.control("Clear the search") != nil }
    let read = (attr(field.element, "AXValue") as? String) ?? ""
    let holder = t.focused.map { "\($0.role) \"\($0.name)\"" } ?? "nothing"
    let names = t.controls.map { "\($0.name) (\($0.role))" }.joined(separator: ", ")
    check("voiceover", theme, "after typing the search field has a button named \"Clear the search\"",
          clear ? "named" : "no such button; field text \"\(read)\", focus \(focusTaken ? "taken" : "not confirmed"), focus now on \(holder); names now: \(names)",
          "\"Clear the search\"", clear)
    // It is not in the scene's control list, which is what the window holds at launch, so its target is measured here.
    if let button = t.control("Clear the search") {
        check("target-size", theme, "\"Clear the search\" accessibility frame", "\(f2(Double(button.frame.width)))x\(f2(Double(button.frame.height))) pt", ">= 24x24 pt",
              button.frame.width >= 24 && button.frame.height >= 24)
    }

    // The scene's bar is at 0.6: a role and a value, so a screen reader hears what it is and how far.
    let bars = descendants(t.window).filter { text($0, "AXRole") == "AXProgressIndicator" }.map { (attr($0, "AXValue") as? NSNumber)?.doubleValue ?? -1 }
    check("voiceover", theme, "the progress bar is an AXProgressIndicator with its value",
          bars.isEmpty ? "no AXProgressIndicator" : "values: \(bars.map { "\($0)" }.joined(separator: ", "))", "0.6", bars.contains { abs($0 - 0.6) < 0.001 })

    // A spinner built without a label reads the library's "Working". Read from the live tree: macOS exposes
    // the spinning ProgressView as AXBusyIndicator (a bar would be AXProgressIndicator), named by AXDescription.
    // Anything else of that kind in the window is only listed when the line fails.
    func progressLike() -> [AXUIElement] {
        descendants(t.window).filter {
            let role = text($0, "AXRole"), kind = text($0, "AXRoleDescription")
            return ["Progress", "Busy", "Indicator"].contains { role.contains($0) || kind.localizedCaseInsensitiveContains($0) }
        }
    }
    func named(_ e: AXUIElement) -> String { [text(e, "AXDescription"), text(e, "AXTitle"), text(e, "AXHelp")].first { !$0.isEmpty } ?? "" }
    let spinnerRoles = ["AXBusyIndicator", "AXProgressIndicator"]
    let working = waitUntil(3) { progressLike().contains { spinnerRoles.contains(text($0, "AXRole")) && named($0) == "Working" } }
    let seen = progressLike().map { "\(text($0, "AXRole")) (\(text($0, "AXRoleDescription"))) \"\(named($0))\"" }.joined(separator: ", ")
    check("voiceover", theme, "the unlabelled spinner is named \"Working\"",
          working ? "named" : "no AXBusyIndicator or AXProgressIndicator named \"Working\"; progress, busy or indicator elements in the window: \(seen.isEmpty ? "none" : seen)",
          "\"Working\"", working)
}

// MARK: Scene marks

/// What VoiceOver reads for the two marks, which the marks scene shows twice each: on the window and on a card.
let proSpoken = "Pro, paid feature", soonSpoken = "Soon, not available yet"

/// The elements that read `spoken`, in any role (a mark is one element with a label, whatever role SwiftUI gives it), the one
/// that holds the words and not a parent that repeats them.
func markElements(_ t: Target, _ spoken: String) -> [AXUIElement] {
    descendants(t.window).filter { el in
        spokenName(el) == spoken && !((attr(el, "AXChildren") as? [AXUIElement]) ?? []).contains { spokenName($0) == spoken }
    }
}

/// The frames of the elements that read `spoken`, top first (the window's mark, then the card's).
func markFrames(_ t: Target, _ spoken: String) -> [CGRect] {
    markElements(t, spoken).compactMap(axFrame).sorted { $0.minY < $1.minY }
}

/// Each mark is one element read as its spoken words, in whatever role the tree gives it (the NOTE says which); the bare word is
/// not read apart from it, by any element.
func marksStrings(_ t: Target) {
    let theme = t.theme
    for (mark, spoken) in [("Pro", proSpoken), ("Soon", soonSpoken)] {
        let both = waitUntil(3) { markElements(t, spoken).count == 2 }
        let found = markElements(t, spoken)
        note("mark-ax", theme, "\(mark) read as: " + (found.isEmpty ? "no element" : found.map { holder(Control(element: $0)) + " \(Control(element: $0).roleDescription)" }.joined(separator: "; ")))
        check("voiceover", theme, "the \(mark) mark is one element read \"\(spoken)\", once on the window and once on a card",
              both ? "2 found" : "\(found.count) found; the window holds \(roleCensus(t))", "2 found", both)
    }
    let bare = t.spoken.filter { $0.name == "Pro" || $0.name == "Soon" }.map { "\($0.role) \"\($0.name)\"" }
    check("voiceover", theme, "no bare word \"Pro\" or \"Soon\" is read apart from its mark", bare.isEmpty ? "none" : bare.joined(separator: ", "), "none", bare.isEmpty)
}

/// Pixels of the marks, from a capture of that window only: each word is text (4.5:1 on its ground), the Pro outline is a
/// shape (3:1 on its ground: the top and the bottom edge, the straight parts of the capsule), and the Soon outline is only
/// reported: it is the border colour, close to invisible, and the word carries the meaning.
func marksPixels(_ t: Target) {
    let theme = t.theme
    let found = waitUntil(5) { markFrames(t, proSpoken).count == 2 && markFrames(t, soonSpoken).count == 2 }
    // The frames are read once, before the capture: run 8 of v0.4.0 read them again inside the loop, got none, and the mode printed no
    // check line at all (16 lines gone, with no FAIL). A mark that is not found twice is a FAIL here, never a skipped loop.
    let frames = [("Pro", proSpoken, markFrames(t, proSpoken)), ("Soon", soonSpoken, markFrames(t, soonSpoken))]
    guard found, frames.allSatisfy({ $0.2.count == 2 }) else {
        check("setup", theme, "both marks found on the window and on a card", "Pro: \(frames[0].2.count), Soon: \(frames[1].2.count); the window holds \(roleCensus(t))",
              "2 and 2", false)
        return
    }
    let shot = capture(t, name: theme)
    note("shot", theme, "\(t.out.path)/\(theme).png, \(shot.width)x\(shot.height) px, scale \(f2(shot.scale))")
    func at(_ p: CGPoint) -> RGB { let q = shot.pixel(p); return shot.px(q.x, q.y) }
    for (mark, _, markRects) in frames {
        for (frame, ground) in zip(markRects, ["the window", "a card"]) {
            // The word: 8 pt in from each side (the mark's padding) and 4 pt from top and bottom, clear of the outline's curve.
            let word = readInk(shot, rect: frame.insetBy(dx: 8, dy: 4))
            check("mark-word", theme, "\(mark) word on \(ground): ink \(hex(word.ink)) on \(hex(word.ground))", f2(word.typical) + ":1", ">= 4.5:1", word.typical >= 4.5)
            if word.worst < 4.5 { note("mark-word", theme, "\(mark) on \(ground): against the weakest ground pixel the ratio is \(f2(word.worst)):1") }
            // The outline: the strongest pixel within 2 pt of each straight edge, against the ground 5 pt outside it.
            for (edge, y, outward) in [("top", frame.minY, -1.0), ("bottom", frame.maxY, 1.0)] {
                let surround = at(CGPoint(x: frame.midX, y: y + outward * 5))
                var best: (ratio: Double, color: RGB) = (0, surround)
                for step in stride(from: -2.0, through: 2.0, by: 0.5) {
                    let color = at(CGPoint(x: frame.midX, y: y + step))
                    if ratio(color, surround) > best.ratio { best = (ratio(color, surround), color) }
                }
                let what = "\(mark) outline (\(edge)) on \(ground): \(hex(best.color)) vs ground \(hex(surround))"
                if mark == "Pro" { check("mark-edge", theme, what, f2(best.ratio) + ":1", ">= 3:1", best.ratio >= 3) }
                else { note("mark-edge", theme, what + ": \(f2(best.ratio)):1, no claim; the word says Soon") }
            }
        }
    }
}

// MARK: Scene fold

/// What VoiceOver reads for the fold chips of the fold scene, top to bottom. Rows of one draw no chip, so they read nothing.
let foldSpoken = ["8 like this, open to see each", "3 like this, open to see each", "2 like this, shown below",
                  "1,000 like this, open to see each"]

/// Each chip is one static text read as its phrase (not AXUnknown: VoiceOver says its kind), and the drawn count ("×8") is
/// not read apart from it.
func foldStrings(_ t: Target) {
    let theme = t.theme
    for spoken in foldSpoken {
        let one = waitUntil(3) { markElements(t, spoken).count == 1 }
        let found = markElements(t, spoken).map { Control(element: $0) }
        note("fold-ax", theme, "\"\(spoken)\" read as: " + (found.isEmpty ? "no element" : found.map { holder($0) + " \($0.roleDescription)" }.joined(separator: "; ")))
        let role = found.first?.role ?? "none"
        check("voiceover", theme, "the chip \"\(spoken)\" is one static text", one ? "1 found, \(role)" : "\(found.count) found; the window holds \(roleCensus(t))",
              "1 found, AXStaticText", one && role == "AXStaticText")
    }
    let bare = t.spoken.filter { $0.name.hasPrefix("×") }.map { "\($0.role) \"\($0.name)\"" }
    check("voiceover", theme, "no drawn count (\"×N\") is read apart from its chip", bare.isEmpty ? "none" : bare.joined(separator: ", "), "none", bare.isEmpty)
}

// MARK: Scene detail

/// The detail scene's title, its fields as VoiceOver reads them, and its Copy button.
let detailTitle = "api.github.com"
let detailFields = ["Program, git", "Port, 443", "Verdict, Allowed", "Seen, 8 times",
                    "SHA-256, 9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"]
let detailCopy = "Copy SHA-256"

/// The title is a heading, each field is one element read "label, value" (the label is not read apart), and the Copy button
/// is a button named for its field.
func detailStrings(_ t: Target) {
    let theme = t.theme
    let heading = waitUntil(3) {
        descendants(t.window).contains { spokenName($0) == detailTitle && (text($0, "AXRole") == "AXHeading" || text($0, "AXRoleDescription") == "heading") }
    }
    check("voiceover", theme, "the title \"\(detailTitle)\" is a heading", heading ? "heading" : "the window holds \(roleCensus(t))", "heading", heading)
    for field in detailFields {
        let n = markElements(t, field).count
        check("voiceover", theme, "the field \"\(field.prefix(40))\" is one element", "\(n) found", "1 found", n == 1)
    }
    let bareLabels = t.spoken.filter { ["Program", "Port", "Verdict", "Seen", "SHA-256"].contains($0.name) }.map { "\($0.role) \"\($0.name)\"" }
    check("voiceover", theme, "no field label is read apart from its value", bareLabels.isEmpty ? "none" : bareLabels.joined(separator: ", "), "none", bareLabels.isEmpty)
    let copy = descendants(t.window).first { spokenName($0) == detailCopy }.map { Control(element: $0) }
    check("voiceover", theme, "the Copy button is a button named \"\(detailCopy)\"", copy.map(holder) ?? "not found; the window holds \(roleCensus(t))",
          "AXButton \"\(detailCopy)\"", copy?.role == "AXButton")
}

// MARK: Scene connection

/// The connection scene's buttons and the lines its parts read, in English (the strings run is light, en).
let connectionButtons = ["Connections", "Rules", "Reports", "Back to Connections", "See the real connection"]
let connectionLines = ["Address check, nothing sent. Before connecting, your system tests each address of the server with a UDP socket to pick the best one. No data goes out.",
                       "No rule for curl, Your rules do not name this program", "Mode: Allow and log, Everything without a rule is allowed and logged",
                       "Rule 1 matched, Deny wget to every website and address r-1", "The mode was not needed: a rule decided first.",
                       "Runner.Worker, /home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker", "bash, /usr/bin/bash", "(earlier not recorded)"]

/// Each place, the back link and the link are buttons by their names; the place not built yet reads "Soon, not available
/// yet" as its value; each step, parent and the explain box's words are one element; the page's name is a heading.
func connectionStrings(_ t: Target) {
    let theme = t.theme
    for name in connectionButtons {
        let found = waitUntil(3) { descendants(t.window).contains { spokenName($0) == name && text($0, "AXRole") == "AXButton" } }
        check("voiceover", theme, "a button named \"\(name)\"", found ? "found" : "not found; the window holds \(roleCensus(t))", "found", found)
    }
    let soon = descendants(t.window).first { spokenName($0) == "Reports" }.map { text($0, "AXValue") } ?? ""
    check("voiceover", theme, "the place not built yet says so", "value \"\(soon)\"", "value \"Soon, not available yet\"", soon == "Soon, not available yet")
    for line in connectionLines {
        let n = markElements(t, line).count
        check("voiceover", theme, "\"\(line.prefix(40))\" is one element", "\(n) found", "1 found", n == 1)
    }
    let heading = descendants(t.window).contains { spokenName($0) == "Connection 12" && (text($0, "AXRole") == "AXHeading" || text($0, "AXRoleDescription") == "heading") }
    check("voiceover", theme, "the page's name \"Connection 12\" is a heading", heading ? "heading" : "the window holds \(roleCensus(t))", "heading", heading)
    let bare = t.spoken.filter { ["/", "Soon"].contains($0.name) }.map { "\($0.role) \"\($0.name)\"" }
    check("voiceover", theme, "the crumb's \"/\" and the word \"Soon\" are not read apart", bare.isEmpty ? "none" : bare.joined(separator: ", "), "none", bare.isEmpty)
}

// MARK: Scene live

/// The live scene's switches by name and value (live, paused, off), and the line that says why nothing arrives.
let liveSwitches = [(name: "Live updates", value: "1"), (name: "Live updates, Paused while you scroll", value: "1"), (name: "Live jobs", value: "0")]
let livePausedLine = "Rows 512 to 524 of 1,000. Paused while you scroll."

/// Each switch is one switch with its name and value, a press on the live one turns it off, and the paused line is one element.
func liveStrings(_ t: Target) {
    let theme = t.theme
    func switches(_ name: String) -> [Control] {
        descendants(t.window).map { Control(element: $0) }.filter { $0.isSwitchLike && $0.name == name }
    }
    for s in liveSwitches {
        let found = waitUntil(3) { switches(s.name).count == 1 }
        let value = switches(s.name).first?.value ?? "none"
        check("voiceover", theme, "one switch named \"\(s.name)\", value \(s.value)", found ? "value \(value)" : "\(switches(s.name).count) found; the window holds \(roleCensus(t))",
              "value \(s.value)", found && value == s.value)
    }
    let bare = descendants(t.window).filter { text($0, "AXRole") == "AXStaticText" && ["Live updates", "Live jobs"].contains(spokenName($0)) }.count
    check("voiceover", theme, "the words beside a switch are not read apart from it", "\(bare) found", "0 found", bare == 0)
    let lines = markElements(t, livePausedLine).count
    check("voiceover", theme, "\"\(livePausedLine)\" is one element", "\(lines) found", "1 found", lines == 1)
    if let live = switches(liveSwitches[0].name).first {
        _ = AXUIElementPerformAction(live.element, "AXPress" as CFString)
        let off = waitUntil(3) { switches(liveSwitches[0].name).first?.value == "0" }
        check("press", theme, "AXPress turns the live switch off", off ? "value 0" : "value \(switches(liveSwitches[0].name).first?.value ?? "none")", "value 0", off)
    }
}

// MARK: Scene checks

/// The checks scene's rows as VoiceOver reads them, each with its status as the value, and the two buttons that open a message.
let checksRows = [(name: "Service answers, daemon", value: "Passed"), (name: "Rules file, rules file", value: "Passed"),
                  (name: "Website names checked, name lookups", value: "Passed"),
                  (name: "Sensor, sensor: 16. 2 of 16 sensor checks need attention.", value: "Needs attention"),
                  (name: "Sensor may start, sensor: permission. The service is not allowed to start its sensor.", value: "Needs attention"),
                  (name: "Connections checked in time, sensor: queue. New connections pass without a check.", value: "Needs attention")]
let checksButtons = ["Details for support: Sensor may start", "Details for support: Connections checked in time"]
let checksMessage = "The sensor was refused: operation not permitted. Give the service the capability it lacks, then restart it."

/// Each row is one element with its status as the value; each message is closed until its button is pressed.
func checksStrings(_ t: Target) {
    let theme = t.theme
    for row in checksRows {
        let one = waitUntil(3) { markElements(t, row.name).count == 1 }
        let value = markElements(t, row.name).first.map { text($0, "AXValue") } ?? "none"
        check("voiceover", theme, "\"\(row.name.prefix(40))\" is one element that says \"\(row.value)\"", one ? "value \"\(value)\"" : "\(markElements(t, row.name).count) found; the window holds \(roleCensus(t))",
              "value \"\(row.value)\"", one && value == row.value)
    }
    func button(_ name: String) -> Control? {
        descendants(t.window).map { Control(element: $0) }.first { $0.role == "AXButton" && spokenName($0.element) == name }
    }
    for name in checksButtons {
        let value = button(name)?.value ?? "none"
        check("voiceover", theme, "a button named \"\(name)\", collapsed", "value \"\(value)\"", "value \"collapsed\"", value == "collapsed")
    }
    let before = markElements(t, checksMessage).count
    if let first = button(checksButtons[0]) { _ = AXUIElementPerformAction(first.element, "AXPress" as CFString) }
    let opened = waitUntil(3) { markElements(t, checksMessage).count == 1 }
    let value = button(checksButtons[0])?.value ?? "none"
    check("press", theme, "AXPress opens the message of the first one", "before \(before), after \(markElements(t, checksMessage).count), value \"\(value)\"",
          "before 0, after 1, value \"expanded\"", before == 0 && opened && value == "expanded")
}

// MARK: Scene isometric

let isometricNames = ["Allowed", "Denied", "Allowed and denied", "Nothing yet", "Stopped", "Needs attention"]
let isometricLabel = "A connection passes the gate"

/// The picture with a label is one image with that name; the five without one are not in the tree, and every name is read.
func isometricStrings(_ t: Target) {
    let theme = t.theme
    let named = waitUntil(3) { markElements(t, isometricLabel).count == 1 }
    let role = markElements(t, isometricLabel).first.map { text($0, "AXRole") } ?? "none"
    check("voiceover", theme, "\"\(isometricLabel)\" is one picture", named ? role : "\(markElements(t, isometricLabel).count) found; the window holds \(roleCensus(t))",
          "AXImage", named && role == "AXImage")
    let images = descendants(t.window).filter { text($0, "AXRole") == "AXImage" }.count
    check("voiceover", theme, "a picture without a label is skipped", "\(images) pictures", "1 picture", images == 1)
    for name in isometricNames {
        let count = markElements(t, name).count
        check("voiceover", theme, "\"\(name)\" is read once", "\(count) found", "1 found", count == 1)
    }
}

// MARK: Scene readout

/// The head's readout reads "Rows 1 to N of 1,000" and the scroll area's value says the same, so VoiceOver gives the rows in
/// view from either.
func readoutStrings(_ t: Target) {
    let theme = t.theme
    func isReadout(_ s: String) -> Bool { s.hasPrefix("Rows 1 to ") && s.hasSuffix(" of 1,000") }
    let found = waitUntil(5) { descendants(t.window).contains { isReadout(spokenName($0)) } }
    // The words: the static text in the head (the scroll area also reads them, as its value).
    let words = descendants(t.window).filter { text($0, "AXRole") == "AXStaticText" && isReadout(spokenName($0)) }.map { Control(element: $0) }
    check("voiceover", theme, "the readout reads \"Rows 1 to N of 1,000\"", found ? words.map(holder).joined(separator: "; ") : "not found; the window holds \(roleCensus(t))",
          "one element", found && words.count == 1)
    let said = words.first.map { spokenName($0.element) } ?? ""
    let holders = descendants(t.window).filter { !said.isEmpty && text($0, "AXRole") == "AXScrollArea" && text($0, "AXValue") == said }.map { Control(element: $0) }
    check("voiceover", theme, "the scroll area's value says the same rows", holders.isEmpty ? "no element holds it as its value" : holders.map(holder).joined(separator: "; "),
          said.isEmpty ? "the readout's words" : "\"\(said)\"", !holders.isEmpty)
}

/// The gallery's sheet (opened by --open-sheet) must say its title as a heading.
func sheetMode(_ t: Target) {
    let theme = t.theme
    let title = "Edit host"
    func headings() -> [AXUIElement] {
        descendants(t.window).filter { text($0, "AXRole") == "AXHeading" || text($0, "AXRoleDescription") == "heading" }
    }
    let found = waitUntil(5) { headings().contains { spokenName($0) == title } }
    let seen = headings().map { "\"\(spokenName($0))\"" }.joined(separator: ", ")
    check("voiceover", theme, "the sheet title \"\(title)\" is read as a heading",
          found ? "heading" : "headings in the tree: \(seen.isEmpty ? "none" : seen)", "a heading \"\(title)\"", found)
}

/// A frame as "x,y WxH" for a line of the log.
func frameText(_ f: CGRect) -> String { "\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))" }

/// What the tree says when a row would not take focus: its own AXFocused, its frame, and what holds focus instead. A row that cannot
/// take focus is a finding, so the evidence is printed, not guessed.
func focusEvidence(_ t: Target, _ c: Control) -> String {
    let flag = (attr(c.element, "AXFocused") as? Bool).map { "\($0)" } ?? "unreadable"
    let held = t.focused.map { "\(holder($0)) frame \(frameText($0.frame))" } ?? "nothing"
    return "AXFocused on the row reads \(flag), row frame \(frameText(c.frame)), focus is on \(held)"
}

/// The row an unnamed Tab stop stands for, found by counting. `anchor` is the place in `order` of the last stop that read as a listed
/// row (or of the row focus was put on), `unnamedRun` how many stops since then read as the bare hosting view. Run 5 of v0.4.0 showed
/// why: a row that was chosen and then not chosen again (Host after Home was pressed; every row after a fold and an unfold) takes Tab
/// focus, but the tree names the focused element as `AXGroup/AXHostingView ""`. The stop exists; only its name is unread.
func rowByPosition(order: [String], anchor: Int, unnamedRun: Int) -> String? {
    let at = anchor + unnamedRun
    return order.indices.contains(at) ? order[at] : nil
}

/// Gives one control keyboard focus the way a person does: AXFocused first (some controls refuse it, the glass theme switch among
/// them), then Tab, one full turn of the Tab order. Tab starts from a defined row: the one before it in the reading order, put in focus
/// with AXFocused first, not from whatever the last control left. `visited` is what held focus after each Tab, for the line that says a
/// control took none: a control that Tab never reaches is a finding, so the stops are printed, not guessed, with `evidence` from the tree.
/// A stop that reads as the bare hosting view is counted by position (`rowByPosition`) and `byPosition` says so: the caller then proves
/// the stop with a key (Space fires the row's event) and a NOTE records that the tree did not name the focused row.
func focusByKeyboard(_ t: Target, _ name: String, order: [String], fka: Bool) -> (ok: Bool, visited: [String], evidence: String, byPosition: Bool) {
    let row = t.control(name)
    if let again = row, t.focus(again) { return (true, [], "", false) }
    let evidence = row.map { focusEvidence(t, $0) } ?? "no row named \"\(name)\" in the tree"
    guard fka else { return (false, [], evidence, false) }
    var anchor: Int?
    if let at = order.firstIndex(of: name), at > 0, let before = t.control(order[at - 1]) {
        if t.focus(before) { anchor = at - 1 }
    }
    var visited: [String] = []
    var unnamedRun = 0
    for _ in 0..<(order.count + 2) {
        t.press(48)
        let stop = t.focused
        visited.append(stop.map { holder($0) } ?? "nothing")
        if let named = stop?.name, let at = order.firstIndex(of: named) {
            anchor = at
            unnamedRun = 0
            if named == name { return (true, visited, evidence, false) }
        } else if let stop, holder(stop).contains("AXHostingView"), let known = anchor {
            unnamedRun += 1
            if rowByPosition(order: order, anchor: known, unnamedRun: unnamedRun) == name {
                note("focus-read", t.theme, "Tab stop \(visited.count) read as \(holder(stop)), not as the row; it is the stop \(unnamedRun) after \"\(order[known])\", which is \"\(name)\" in the reading order")
                return (true, visited, evidence, true)
            }
        } else {
            anchor = nil
            unnamedRun = 0
        }
    }
    return (false, visited, evidence, false)
}

/// The UNPROVEN text for a control that took no keyboard focus, with the stops Tab visited and what the tree said about the row.
func noFocusText(_ name: String, fka: Bool, visited: [String], evidence: String = "", then: String) -> String {
    "\"\(name)\" does not take keyboard focus with Keyboard navigation \(fka ? "on" : "off"), so \(then). Tab visited: \(visited.isEmpty ? "no stop (no Tab was sent)" : visited.joined(separator: " > "))\(evidence.isEmpty ? "" : ". Evidence: \(evidence)")"
}

func keysMode(_ t: Target) {
    let theme = t.theme
    let fka = NSApplication.shared.isFullKeyboardAccessEnabled
    note("keyboard", theme, "System Settings > Keyboard > Keyboard navigation is \(fka ? "ON" : "OFF") (read only; this script never changes it)")

    // Tab order. Expected: the reading order of the controls, as the accessibility tree lists them, then the scene's last stop.
    let order = t.controls.map(\.name)
    // The last stop (the sidebar's divider) is not a listed control: it is found in any role by what it reads, and its role, subrole and
    // frame are printed. A scene that names one the tree does not hold fails here, not as an unexplained extra stop.
    var lastStopLabel: String?
    if let lastStop = t.scene.lastStop {
        let found = descendants(t.window).first { spokenName($0) == lastStop }
        lastStopLabel = found.map { holder(Control(element: $0)) }
        let f = found.flatMap(axFrame)
        note("divider-ax", theme, "\"\(lastStop)\" read as \(lastStopLabel ?? "no element"), frame \(f.map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" } ?? "?"), window \(axFrame(t.window).map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" } ?? "?")")
        check("voiceover", theme, "the element \"\(lastStop)\" is in the tree, in any role", lastStopLabel ?? "not in the accessibility tree", "present", found != nil)
    }
    let expectedOrder = order + (lastStopLabel.map { [$0] } ?? [])
    // A stop that is not a listed control is kept, named by role and words, and the walk goes on: one run then records the whole turn.
    func label(_ c: Control?) -> String { c.map { order.contains($0.name) ? $0.name : holder($0) } ?? "nothing holds focus" }
    // The keys start from a known row: focus is put there with AXFocused before any key is sent (run 3 started from the search field's leftover focus).
    if let start = t.scene.startsOn {
        let put = focusByKeyboard(t, start, order: expectedOrder, fka: fka)
        note("keys-start", theme, put.ok ? "focus put on \"\(start)\" before any key" : "\"\(start)\" took no focus; \(put.evidence)")
    }
    var seen: [String] = []
    var outside: [String] = []
    var ended = "the turn used every Tab it was given"
    if let first = t.focused { seen.append(label(first)) }
    for _ in 0..<(expectedOrder.count + 3) {
        t.press(48)
        let stop = label(t.focused)
        // Only a row of the scrolling list is measured, and only vertically: the width handle is the scene's last stop, on the window's edge.
        if t.scene.revealsFocus, let held = t.focused, !held.name.isEmpty, stop != lastStopLabel, let win = axFrame(t.window),
           !insideVertically(held.frame, window: win) {
            outside.append("\"\(stop)\" at \(frameText(held.frame)) (y \(held.frame.minY) to \(held.frame.maxY)), window \(frameText(win)) (y \(win.minY) to \(win.maxY))")
        }
        if stop == seen.first { ended = "Tab came back to \"\(stop)\""; break }
        if seen.contains(stop) { ended = "Tab reached \"\(stop)\" a second time"; break }
        seen.append(stop)
    }
    if t.scene.revealsFocus {
        check("keys", theme, "every Tab stop is inside the window frame (a focused row is scrolled into view)",
              outside.isEmpty ? "all \(seen.count) stops inside" : outside.joined(separator: "; "), "inside the window", outside.isEmpty)
    }
    let unlisted = seen.filter { !expectedOrder.contains($0) }
    note("tab-order", theme, "Tab stops found: \(seen.joined(separator: " > "))")
    note("tab-stop", theme, "the walk ended after \(seen.count) stops: \(ended)\(unlisted.isEmpty ? "" : "; stops that are not listed controls: \(unlisted.joined(separator: ", "))")")
    if fka {
        // The walk may start anywhere (the search field has focus at launch), so the order is compared as a rotation.
        let start = seen.first.flatMap { expectedOrder.firstIndex(of: $0) } ?? 0
        let rotated = Array(expectedOrder[start...] + expectedOrder[..<start])
        check("tab-order", theme, "Tab visits every control in reading order", seen.joined(separator: " > "), rotated.joined(separator: " > "), seen == rotated)
        if seen != rotated, let at = zip(seen, rotated).enumerated().first(where: { $0.element.0 != $0.element.1 })?.offset ?? (seen.count < rotated.count ? seen.count : nil) {
            note("tab-order", theme, "first difference at stop \(at + 1): expected \"\(at < rotated.count ? rotated[at] : "no more stops")\", Tab went to \"\(at < seen.count ? seen[at] : "no stop")\"")
        }
        // The divider stands right after the last listed control (the pinned footer), whatever the walk's start.
        if let lastStopLabel, let footer = order.last {
            let after = seen.firstIndex(of: footer).flatMap { i in i + 1 < seen.count ? seen[i + 1] : seen.first }
            check("tab-order", theme, "the divider follows the footer: the stop after \"\(footer)\" is the divider", after.map { "\"\($0)\"" } ?? "no stop", "\"\(lastStopLabel)\"", after == lastStopLabel)
        }
    } else {
        unproven("tab-order", theme, "with Keyboard navigation off macOS keeps Tab on text fields, so the order of \(expectedOrder.count) controls cannot be walked; rerun after turning Keyboard navigation on yourself")
    }

    // Space and Return, on every control that takes focus. A control that will not take focus is reported, not skipped silently.
    for e in t.scene.expected where e.role != "AXTextField" {
        guard let c = t.control(e.name) else { continue }
        // Some controls (the glass theme switch) refuse AXFocused but take focus from Tab: reach them the way a user does.
        var visited: [String] = [], evidence = ""
        func focusOrTab(_ name: String) -> Bool {
            let reached = focusByKeyboard(t, name, order: order, fka: fka)
            visited = reached.visited
            evidence = reached.evidence
            return reached.ok
        }
        guard focusOrTab(e.name) else {
            unproven("keys", theme, noFocusText(e.name, fka: fka, visited: visited, evidence: evidence, then: "Space and Return could not be sent to it"))
            continue
        }
        if e.role == "AXMenuButton" {
            t.press(49)
            let opened = ((attr(c.element, "AXChildren") as? [AXUIElement]) ?? []).contains { text($0, "AXRole") == "AXMenu" }
            check("keys", theme, "Space on focused \"\(e.name)\" opens its menu", opened ? "menu open" : "no menu", "menu open", opened)
            t.press(53)
            let closed = !((attr(c.element, "AXChildren") as? [AXUIElement]) ?? []).contains { text($0, "AXRole") == "AXMenu" }
            check("keys", theme, "Escape closes the menu of \"\(e.name)\"", closed ? "closed" : "still open", "closed", closed)
            _ = t.focus(c)
            t.press(36)
            let opened2 = ((attr(c.element, "AXChildren") as? [AXUIElement]) ?? []).contains { text($0, "AXRole") == "AXMenu" }
            note("keys", theme, "Return on focused \"\(e.name)\" \(opened2 ? "opens" : "does not open") its menu (system menu-button behaviour)")
            if opened2 { t.press(53) }
        } else if let event = e.pressEvent {
            // Space presses a focused button. Return presses only the window's default button, so on any other
            // button it is reported, not failed (the same system behaviour as Return on the menu buttons above).
            for (keyName, code) in [("Space", CGKeyCode(49)), ("Return", CGKeyCode(36))] {
                guard focusOrTab(e.name) else { continue }
                let before = t.windowTitle
                t.press(code)
                let fired = t.windowTitle != before && t.windowTitle.contains(event)
                if keyName == "Space" {
                    check("keys", theme, "Space on focused \"\(e.name)\"", t.windowTitle == before ? "no event" : t.windowTitle, "event \"\(event)\"", fired)
                } else {
                    note("keys", theme, "Return on focused \"\(e.name)\" \(fired ? "presses it" : "does not press it") (a button that is not the default button ignores Return on macOS)")
                }
            }
        }
    }
    t.scene.keys?(t)
}

// MARK: Scene sidebar-a

/// The pixel checks of the Mac sidebar, from a capture of that window only. Ratios are read from the capture, never from
/// token values. A row's accessibility frame is the whole 32 pt row; the reads sit inside it, clear of its edges.
func sidebarAPixels(_ t: Target) {
    let theme = t.theme
    // The search capsule must not be focused: its edge is the unfocused one. Put focus on Home, a row nothing below reads.
    if let home = t.control("Home") { _ = t.focus(home) }
    guard let search = t.control("Search"), let cache = t.control("Cache"), let header = t.control("Targets"),
          let chosen = t.control(sidebarAStart), let copy = t.control("Copy") else {
        check("setup", theme, "sidebar controls found", "missing", "all", false); return
    }
    let shot = capture(t, name: theme)
    note("shot", theme, "\(t.out.path)/\(theme).png, \(shot.width)x\(shot.height) px, scale \(f2(shot.scale))")
    func at(_ p: CGPoint) -> RGB { let q = shot.pixel(p); return shot.px(q.x, q.y) }
    func ink(_ id: String, _ what: String, _ rect: CGRect, _ need: Double) {
        let r = readInk(shot, rect: rect)
        check(id, theme, "\(what): ink \(hex(r.ink)) on \(hex(r.ground))", f2(r.typical) + ":1", ">= \(f2(need)):1", r.typical >= need)
        if r.worst < need { note(id, theme, "against the weakest ground pixel the ratio is \(f2(r.worst)):1") }
    }
    /// The glyph and the start of the name: from the row's first glyph (12 pt in) to about 110 pt, between its top and bottom padding.
    func label(_ f: CGRect, width: Double = 110) -> CGRect { CGRect(x: f.minX + 12, y: f.minY + 6, width: min(f.width - 24, width), height: f.height - 12) }

    ink("row-text", "row name (text2) on the window ground", label(cache.frame), 4.5)
    ink("section-label", "section title (text3) on the window ground", label(header.frame, width: 90), 4.5)
    ink("selected-text", "selected row name on its panel fill", label(chosen.frame), 4.5)
    // The marker is 4 pt wide, 4 pt in from the row's edge; the panel fill is read at the row's right end, clear of any count.
    let f = chosen.frame
    let marker = at(CGPoint(x: f.minX + 6, y: f.midY)), panel = at(CGPoint(x: f.maxX - 24, y: f.midY))
    check("selected-marker", theme, "selected marker \(hex(marker)) against panel \(hex(panel))", f2(ratio(marker, panel)) + ":1", ">= 3:1", ratio(marker, panel) >= 3)
    // The count's pill ends 12 pt from the row's end; read the 20 pt of it that is always fill and text.
    let c = copy.frame
    ink("count", "count (accentFg) on its pill", CGRect(x: c.maxX - 12 - 21, y: c.midY - 7, width: 20, height: 14), 4.5)
    // The search label sits on the field fill: the glyph and the first of the word.
    ink("search-label", "search label (placeholder colour) on the field fill", label(search.frame, width: 90), 4.5)
    // The unfocused search edge against the window ground above and below it (the capsule's straight top and bottom).
    let s = search.frame
    for (name, y, outward) in [("top", s.minY, -1.0), ("bottom", s.maxY, 1.0)] {
        let surround = at(CGPoint(x: s.midX, y: y + outward * 7))
        var best: (ratio: Double, color: RGB) = (0, surround)
        for step in stride(from: -4.0, through: 4.0, by: 0.5) {
            let color = at(CGPoint(x: s.midX, y: y + step))
            if ratio(color, surround) > best.ratio { best = (ratio(color, surround), color) }
        }
        check("search-edge", theme, "unfocused search edge (\(name)) \(hex(best.color)) vs surround \(hex(surround))", f2(best.ratio) + ":1", ">= 3:1", best.ratio >= 3)
    }
    // M1: a folded section that holds the chosen place (Targets, while Host is chosen) shows the marker colour as a dot on
    // its header, left of the chevron: 12 pt padding, the 8 pt chevron, the 8 pt label-icon gap, then the 8 pt dot. The read
    // is the 22 pt around it, mostly ground, so the dot is the ink. Open, the same spot is bare ground.
    func dotSpot(_ f: CGRect) -> CGRect { CGRect(x: f.maxX - 44, y: f.midY - 7, width: 22, height: 14) }
    let bare = readInk(shot, rect: dotSpot(header.frame))
    check("folded-dot", theme, "the header \"Targets\" shows no dot while it is open (ink \(hex(bare.ink)) on \(hex(bare.ground)))",
          f2(bare.typical) + ":1", "< 1.5:1", bare.typical < 1.5)
    let folded = AXUIElementPerformAction(header.element, "AXPress" as CFString) == .success
        && waitUntil(3) { t.control("Cloud") == nil } && waitUntil(3) { t.control("Targets")?.value.hasPrefix("collapsed") == true }
    guard folded, let foldedHeader = t.control("Targets") else {
        check("folded-dot", theme, "the header \"Targets\" folds", "did not fold", "folded", false); return
    }
    usleep(500_000)
    let after = capture(t, name: theme + "-folded")
    let dot = readInk(after, rect: dotSpot(foldedHeader.frame))
    check("folded-dot", theme, "folded \"Targets\" (it holds the chosen \"\(sidebarAStart)\") shows the marker dot \(hex(dot.ink)) on \(hex(dot.ground))",
          f2(dot.typical) + ":1", ">= 3:1", dot.typical >= 3)
}

/// Names that depend on an action, and the one name of the container (proven, not assumed).
func sidebarAAfterActions(_ t: Target) {
    let theme = t.theme
    let named = descendants(t.window).contains { text($0, "AXDescription") == "Sidebar" || text($0, "AXTitle") == "Sidebar" }
    check("voiceover", theme, "the container is named \"Sidebar\"", named ? "named" : "no element named Sidebar", "named", named)
    // A header: AXPress folds it, so its rows leave the tree and its value says "collapsed"; a second press restores both.
    let title = "Targets", row = "Cloud"
    // The row presses before this ended on Settings, so Targets holds no chosen place now and its header rightly reads "collapsed"
    // alone (run 2 read that and expected the name). Choose Host again, as at launch, before the fold is read.
    if let place = t.control(sidebarAStart) { _ = AXUIElementPerformAction(place.element, "AXPress" as CFString) }
    let chosenAgain = waitUntil(3) { t.control(sidebarAStart)?.selected == true }
    check("voiceover", theme, "\"\(sidebarAStart)\" is chosen again before the folded header is read", chosenAgain ? "chosen" : "not chosen", "chosen", chosenAgain)
    guard let header = t.control(title) else { check("voiceover", theme, "header \"\(title)\" found", "missing", "present", false); return }
    let pressed = AXUIElementPerformAction(header.element, "AXPress" as CFString) == .success
    let gone = pressed && waitUntil(3) { t.control(row) == nil }
    // Targets holds the chosen place, so its folded header names it; a folded section that does not hold it reads "collapsed" alone.
    let folded = "collapsed, \(sidebarAStart) selected"
    let collapsed = waitUntil(3) { t.control(title)?.value == folded }
    check("voiceover", theme, "AXPress on \"\(title)\" folds it: its row \"\(row)\" leaves the tree", gone ? "row gone" : "row still in the tree", "row gone", gone)
    check("voiceover", theme, "a folded header that holds the chosen place reads \"\(folded)\"", "AXValue \"\(t.control(title)?.value ?? "")\"", "\"\(folded)\"", collapsed)
    if let again = t.control(title) { _ = AXUIElementPerformAction(again.element, "AXPress" as CFString) }
    let back = waitUntil(3) { t.control(row) != nil }
    let open = waitUntil(3) { t.control(title)?.value == "expanded" }
    check("voiceover", theme, "a second AXPress restores \"\(row)\" and the value \"expanded\"", back && open ? "restored" : "row \(back ? "back" : "gone"), value \"\(t.control(title)?.value ?? "")\"", "restored", back && open)
    // A folded section that does not hold the chosen place says "collapsed" and no name.
    let other = "Komando's own", otherRow = "Snippet"
    guard let otherHeader = t.control(other) else { check("voiceover", theme, "header \"\(other)\" found", "missing", "present", false); return }
    let otherFolded = AXUIElementPerformAction(otherHeader.element, "AXPress" as CFString) == .success
        && waitUntil(3) { t.control(otherRow) == nil } && waitUntil(3) { t.control(other)?.value == "collapsed" }
    check("voiceover", theme, "a folded header that does not hold the chosen place reads \"collapsed\" alone", "AXValue \"\(t.control(other)?.value ?? "")\"", "\"collapsed\"", otherFolded)
    if let again = t.control(other) { _ = AXUIElementPerformAction(again.element, "AXPress" as CFString) }
    _ = waitUntil(3) { t.control(otherRow) != nil }
}

/// Keys: Space on a header folds it and takes its rows out of the Tab order; Tab to the last row scrolls it into the window.
func sidebarAKeys(_ t: Target) {
    let theme = t.theme
    guard NSApplication.shared.isFullKeyboardAccessEnabled else {
        unproven("keys", theme, "with Keyboard navigation off Space and Tab cannot be sent to the sidebar's headers and rows; rerun after turning it on yourself")
        return
    }
    let folded = "Across types", next = "Komando's own", inside = "Copy", last = "Agent", before = "Doctor"
    let order = t.controls.map(\.name)
    let header = focusByKeyboard(t, folded, order: order, fka: true)
    guard header.ok else {
        unproven("keys", theme, noFocusText(folded, fka: true, visited: header.visited, evidence: header.evidence, then: "Space could not be sent to it")); return
    }
    t.press(49)
    let gone = waitUntil(3) { t.control(inside) == nil }
    check("keys", theme, "Space on the focused header \"\(folded)\" folds it: \"\(inside)\" leaves the tree", gone ? "row gone" : "row still in the tree", "row gone", gone)
    // The next Tab stop after the folded header is the next header: the folded rows are out of the Tab order.
    t.press(48)
    let stop = t.focused?.name ?? "none"
    check("keys", theme, "after Tab from the folded header the next stop skips the folded rows", "\"\(stop)\"", "\"\(next)\"", stop == next)
    if focusByKeyboard(t, folded, order: order, fka: true).ok { t.press(49) }
    let back = waitUntil(3) { t.control(inside) != nil }
    check("keys", theme, "a second Space on \"\(folded)\" restores \"\(inside)\"", back ? "restored" : "still folded", "restored", back)
    // The window is 680 high with every section open, so the last rows start below the fold. Tab reaches \(last) and it must scroll in.
    let doctor = focusByKeyboard(t, before, order: order, fka: true)
    guard doctor.ok else {
        unproven("keys", theme, noFocusText(before, fka: true, visited: doctor.visited, evidence: doctor.evidence, then: "Tab could not be sent on to \"\(last)\"")); return
    }
    t.press(48)
    // After a fold and an unfold the tree may read the focused row as the bare hosting view (run 5): the stop after "Doctor" is then
    // "Agent" by position, and Space proves it, because Space on the focused row fires its event ("agent" in the window title).
    var arrived = t.focused?.name == last
    if !arrived, let stop = t.focused, holder(stop).contains("AXHostingView") {
        let titleBefore = t.windowTitle
        t.press(49)
        arrived = t.windowTitle != titleBefore && t.windowTitle.contains(last.lowercased())
        note("focus-read", theme, "the stop after \"\(before)\" read as \(holder(stop)), not as the row; Space \(arrived ? "fired" : "did not fire") the event \"\(last.lowercased())\" (window title now \"\(t.windowTitle)\")")
    }
    let inWindow = arrived && waitUntil(2) {
        guard let row = t.control(last), let win = axFrame(t.window) else { return false }
        return win.insetBy(dx: -1, dy: -1).contains(row.frame)
    }
    let frame = t.control(last)?.frame ?? .zero
    check("keys", theme, "after Tab to the last row \"\(last)\" it is inside the window frame (scrolled into view)",
          arrived ? "frame \(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height)); window \(axFrame(t.window).map { "\(Int($0.minY))..\(Int($0.maxY))" } ?? "?")" : "focus is on \"\(t.focused?.name ?? "none")\"",
          "row inside the window", inWindow)
}

// MARK: Scene sidebar-b

/// The pixel checks of the rail, from a capture of that window only. A rail item's accessibility frame is the whole 64 by 52
/// button; the glyph sits in its top half and the short title in its lower half, clear of the marker at the leading edge.
func sidebarBPixels(_ t: Target) {
    let theme = t.theme
    // No rail item may sit under focus when measured: put focus on the avatar, whose reads are not taken here.
    if let avatar = t.control(profileSpoken) { _ = t.focus(avatar) }
    guard let chosen = t.control(sidebarBStartArea), let across = t.control("Across") else {
        check("setup", theme, "rail items found", "missing", "all", false); return
    }
    let shot = capture(t, name: theme)
    note("shot", theme, "\(t.out.path)/\(theme).png, \(shot.width)x\(shot.height) px, scale \(f2(shot.scale))")
    func at(_ p: CGPoint) -> RGB { let q = shot.pixel(p); return shot.px(q.x, q.y) }
    func ink(_ id: String, _ what: String, _ rect: CGRect, _ need: Double) {
        let r = readInk(shot, rect: rect)
        check(id, theme, "\(what): ink \(hex(r.ink)) on \(hex(r.ground))", f2(r.typical) + ":1", ">= \(f2(need)):1", r.typical >= need)
        if r.worst < need { note(id, theme, "against the weakest ground pixel the ratio is \(f2(r.worst)):1") }
    }
    /// The short title: the lower half of the item, from the marker's clear edge to the item's far side.
    func title(_ f: CGRect) -> CGRect { CGRect(x: f.minX + 10, y: f.midY + 4, width: f.width - 14, height: f.height / 2 - 7) }
    /// The glyph: 24 pt wide, centred, in the item's top half.
    func glyph(_ f: CGRect) -> CGRect { CGRect(x: f.midX - 12, y: f.minY + 5, width: 24, height: 22) }

    ink("rail-label", "rail area title (text2) on the window ground", title(across.frame), 4.5)
    ink("rail-glyph", "rail area glyph (text2) on the window ground", glyph(across.frame), 4.5)
    ink("rail-selected-label", "chosen area title on its panel fill", title(chosen.frame), 4.5)
    // The marker is 4 pt wide, 4 pt in from the item's edge, and as tall as the glyph (20 pt from 6 pt below the item's top, ending 4 pt above
    // the title): its middle is 16 pt down, not the item's middle. The panel fill is read at the item's right end, clear of the label.
    let f = chosen.frame
    let marker = at(CGPoint(x: f.minX + 6, y: f.minY + 16)), panel = at(CGPoint(x: f.maxX - 4, y: f.minY + 16))
    check("rail-marker", theme, "rail marker \(hex(marker)) against panel \(hex(panel))", f2(ratio(marker, panel)) + ":1", ">= 3:1", ratio(marker, panel) >= 3)
    // No title is cut: each is drawn at least as wide as it is set at the smallest scale (0.85, G.Row.railTitleScale), less 1.5 pt for the
    // anti-aliased edge. When the label room was 32 pt, "Targets" (42.1 pt set) drew about 32 pt: that fails here.
    for name in sidebarBRailNames {
        guard let item = t.control(name) else { continue }
        let drawn = railTitleDrawnWidth(shot, item.frame), need = setTitleWidth(name) * 0.85 - 1.5
        check("rail-title-width", theme, "\"\(name)\" is drawn whole, not cut with an ellipsis", "drawn \(f2(drawn)) pt, set \(f2(setTitleWidth(name))) pt", ">= \(f2(need)) pt", drawn >= need)
    }
}

/// How wide a rail item's title is drawn, in points, from the capture: twice the distance from the item's centre line to the
/// rightmost inked pixel of the title row (the title is centred, so the marker at the left edge does not count). A title that
/// the rail cut to "Targe…" reads about 32 pt; a title that fits reads its set width, or that width at the smallest scale.
func railTitleDrawnWidth(_ shot: Shot, _ f: CGRect) -> Double {
    let a = shot.pixel(CGPoint(x: f.midX, y: f.midY + 4)), b = shot.pixel(CGPoint(x: f.maxX - 2, y: f.maxY - 3))
    var region: [RGB] = []
    for y in a.y..<b.y { for x in a.x..<b.x { region.append(shot.px(x, y)) } }
    let ground = region.sorted { lum($0) < lum($1) }[region.count / 2]
    var right = a.x
    for y in a.y..<b.y { for x in a.x..<b.x where colorGap(shot.px(x, y), ground) > 0.2 { right = max(right, x) } }
    return 2 * Double(right - a.x + 1) / shot.scale
}

/// The width of `title` as the 12 pt caption sets it, with no scaling and no cut (CoreText).
func setTitleWidth(_ title: String) -> Double {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 12)]))
    return CTLineGetTypographicBounds(line, nil, nil, nil)
}

/// Names and sizes that only show once the scene is read, and what AXPress does to the column.
func sidebarBAfterActions(_ t: Target) {
    let theme = t.theme
    let named = descendants(t.window).contains { text($0, "AXDescription") == "Sidebar" || text($0, "AXTitle") == "Sidebar" }
    check("voiceover", theme, "the rail is named \"Sidebar\"", named ? "named" : "no element named Sidebar", "named", named)
    let headings = descendants(t.window).filter { text($0, "AXRole") == "AXHeading" || text($0, "AXRoleDescription") == "heading" }.map(spokenName)
    check("voiceover", theme, "the column's title \"Targets\" is read as a heading", headings.isEmpty ? "no heading in the tree" : headings.joined(separator: ", "), "a heading \"Targets\"", headings.contains("Targets"))
    // A rail item and the avatar are touch-sized by the plan (44 by 44 or more), more than the 24 by 24 of WCAG 2.5.8.
    for name in sidebarBRailNames + [profileSpoken] {
        guard let c = t.control(name) else { continue }
        check("target-size", theme, "\"\(name)\" accessibility frame is a 44 pt target", "\(f2(Double(c.frame.width)))x\(f2(Double(c.frame.height))) pt", ">= 44x44 pt", c.frame.width >= 44 && c.frame.height >= 44)
    }
    // AXPress on another area replaces the column's rows: the names change, and the chosen area moves.
    let about = sidebarASections[3].places, targets = sidebarASections[0].places
    guard let item = t.control("About") else { check("voiceover", theme, "rail item \"About\" found", "missing", "present", false); return }
    let pressed = AXUIElementPerformAction(item.element, "AXPress" as CFString) == .success
    let swapped = pressed && waitUntil(3) { about.allSatisfy { t.control($0) != nil } && targets.allSatisfy { t.control($0) == nil } }
    check("voiceover", theme, "AXPress on \"About\" replaces the column's rows with its \(about.count) places", swapped ? "rows replaced" : "rows now: \(t.controls.map(\.name).joined(separator: ", "))", "\(about.joined(separator: ", "))", swapped)
    let moved = waitUntil(3) { t.control("About")?.selected == true && t.control("Targets")?.selected == false }
    check("voiceover", theme, "the chosen area moves to \"About\"", "About selected \(t.control("About")?.selected == true), Targets selected \(t.control("Targets")?.selected == true)", "About only", moved)
    // Home and Settings have no column: pressing Home takes every column row and the search out of the tree.
    guard let home = t.control("Home") else { check("voiceover", theme, "rail item \"Home\" found", "missing", "present", false); return }
    _ = AXUIElementPerformAction(home.element, "AXPress" as CFString)
    let bare = waitUntil(3) { about.allSatisfy { t.control($0) == nil } && t.control("Search") == nil }
    check("voiceover", theme, "AXPress on \"Home\" shows no column: no rows and no search", bare ? "column gone" : "rows now: \(t.controls.map(\.name).joined(separator: ", "))", "rail only", bare)
}

/// Keys: Space on a rail item chooses that area. The Tab order (rail, then its footer, then the column) is the generic walk.
func sidebarBKeys(_ t: Target) {
    let theme = t.theme
    guard NSApplication.shared.isFullKeyboardAccessEnabled else {
        unproven("keys", theme, "with Keyboard navigation off Space and Tab cannot be sent to the rail; rerun after turning it on yourself")
        return
    }
    let area = "Across", row = sidebarASections[1].places[0]
    let item = focusByKeyboard(t, area, order: t.controls.map(\.name), fka: true)
    guard item.ok else {
        unproven("keys", theme, noFocusText(area, fka: true, visited: item.visited, evidence: item.evidence, then: "Space could not be sent to it")); return
    }
    t.press(49)
    let shown = waitUntil(3) { t.control(row) != nil && t.control("Host") == nil }
    check("keys", theme, "Space on the focused rail item \"\(area)\" shows its column: \"\(row)\" appears", shown ? "column replaced" : "rows now: \(t.controls.map(\.name).joined(separator: ", "))", "\"\(row)\" in the tree", shown)
}

// MARK: Scene profile

/// The pixel checks of the profile card, from a capture of that window only. The row is 52 high with the 32 tile 12 in from its
/// edge; the name is the upper line and the detail the lower line, to the right of the tile. At rest the row is the bordered account card: `card` fill, a `border` hairline.
func profilePixels(_ t: Target) {
    let theme = t.theme
    guard let card = t.control(profileSpoken) else { check("setup", theme, "the profile card found", "missing", "present", false); return }
    let shot = capture(t, name: theme)
    note("shot", theme, "\(t.out.path)/\(theme).png, \(shot.width)x\(shot.height) px, scale \(f2(shot.scale))")
    func ink(_ id: String, _ what: String, _ rect: CGRect, _ need: Double) {
        let r = readInk(shot, rect: rect)
        check(id, theme, "\(what): ink \(hex(r.ink)) on \(hex(r.ground))", f2(r.typical) + ":1", ">= \(f2(need)):1", r.typical >= need)
        if r.worst < need { note(id, theme, "against the weakest ground pixel the ratio is \(f2(r.worst)):1") }
    }
    let f = card.frame
    // The initial sits in the middle of the 32 tile: the 14 pt square around its centre is the fill and the letter.
    ink("avatar-initial", "avatar initial (onAvatar) on the avatar fill", CGRect(x: f.minX + 12 + 16 - 7, y: f.midY - 7, width: 14, height: 14), 4.5)
    ink("profile-name", "name (text) on the card", CGRect(x: f.minX + 56, y: f.minY + 10, width: 70, height: 15), 4.5)
    ink("profile-detail", "detail line (text2) on the card", CGRect(x: f.minX + 56, y: f.minY + 27, width: 70, height: 14), 4.5)
    // The card's border: within 2 pt of the row's left edge, mid-height, one pixel column differs from the fill 8 pt inside it (border/card is 1.2:1, so the
    // gap is small: 0.02 of the 0 to 1.73 colour distance, well above the anti-aliasing of a flat fill).
    func at(_ p: CGPoint) -> RGB { let q = shot.pixel(p); return shot.px(q.x, q.y) }
    let fill = at(CGPoint(x: f.minX + 8, y: f.midY))
    var edge = 0.0
    for step in -1...2 { edge = max(edge, colorGap(at(CGPoint(x: f.minX + CGFloat(step) * 0.5, y: f.midY)), fill)) }
    check("profile-card-edge", theme, "the row draws a border at its edge, not a bare row (fill \(hex(fill)))", "largest gap \(f2(edge))", ">= 0.02", edge >= 0.02)
}

/// What AXPress does to the card: the profile menu opens as a popover, holding its rows; Escape closes it.
func profileAfterActions(_ t: Target) {
    let theme = t.theme
    check("voiceover", theme, "no popover is open before the card is pressed", "\(t.popoverChildren.count) children", "none", t.popoverChildren.isEmpty)
    guard let card = t.control(profileSpoken) else { check("voiceover", theme, "the profile card found", "missing", "present", false); return }
    let pressed = AXUIElementPerformAction(card.element, "AXPress" as CFString) == .success
    let rows = ["Appearance", "Upgrade…", "Settings…"]
    let opened = pressed && waitUntil(3) { let names = t.popoverChildren.map(\.name); return rows.allSatisfy(names.contains) }
    let seen = t.popoverChildren.map { "\($0.role) \"\($0.name)\"" }.joined(separator: ", ")
    check("voiceover", theme, "AXPress on the card opens a popover holding \(rows.joined(separator: ", "))", opened ? "popover open" : "popover holds: \(seen.isEmpty ? "nothing" : seen)", "the three rows", opened)
    t.press(53)
    let closed = waitUntil(3) { t.popoverChildren.isEmpty }
    check("voiceover", theme, "Escape closes the popover", closed ? "closed" : "still open", "closed", closed)
}

/// Keys: Space on the focused card opens the menu, Escape closes it, and focus is back on the card.
func profileKeys(_ t: Target) {
    let theme = t.theme
    let fka = NSApplication.shared.isFullKeyboardAccessEnabled
    let card = focusByKeyboard(t, profileSpoken, order: t.controls.map(\.name), fka: fka)
    guard card.ok else {
        unproven("keys", theme, noFocusText(profileSpoken, fka: fka, visited: card.visited, evidence: card.evidence, then: "Space could not be sent to it")); return
    }
    t.press(49)
    let opened = waitUntil(3) { !t.popoverChildren.isEmpty }
    check("keys", theme, "Space on the focused card opens the profile menu", opened ? "popover open" : "no popover", "popover open", opened)
    t.press(53)
    let closed = waitUntil(3) { t.popoverChildren.isEmpty }
    check("keys", theme, "Escape closes the profile menu", closed ? "closed" : "still open", "closed", closed)
    let back = waitUntil(3) { t.focused?.name == profileSpoken }
    check("keys", theme, "focus returns to the card after Escape", "focus is on \"\(t.focused?.name ?? "none")\"", "\"\(profileSpoken)\"", back)
}

// MARK: Focus ring (run 8 of v0.4.0)

/// What changed in a control's frame (grown by the ring's reach) between a capture without focus and one with it.
struct RingReading {
    /// Pixels whose colour moved by more than 8% in any channel.
    let changed: Int
    /// The changed pixel that is furthest from its old colour: the ring's ink (after) and the ground it replaced (before).
    let ink: RGB
    let ground: RGB
    /// Contrast of that ink against that ground (WCAG 1.4.11 asks 3:1 of a focus indicator).
    let contrast: Double
    /// Pixels a 2 pt ring along the frame's edge would cover, from the frame size and the capture's scale.
    let expected: Int
}

/// The ring is 2 pt wide and sits inside the shape (a row) or up to 4 pt outside it (a capsule), so the region is the frame grown by 6 pt.
func ringReading(before: Shot, after: Shot, rect: CGRect) -> RingReading {
    let grown = rect.insetBy(dx: -6, dy: -6)
    let a = after.pixel(grown.origin), b = after.pixel(CGPoint(x: grown.maxX, y: grown.maxY))
    var changed = 0
    var best: (gap: Double, ink: RGB, ground: RGB) = (0, (0, 0, 0), (0, 0, 0))
    for y in max(a.y, 0)..<min(b.y, min(before.height, after.height)) {
        for x in max(a.x, 0)..<min(b.x, min(before.width, after.width)) {
            let was = before.px(x, y), now = after.px(x, y)
            let gap = max(abs(was.r - now.r), abs(was.g - now.g), abs(was.b - now.b))
            guard gap > 0.08 else { continue }
            changed += 1
            if gap > best.gap { best = (gap, now, was) }
        }
    }
    let edge = Double(2 * (rect.width + rect.height)) * 2 * after.scale * after.scale
    return RingReading(changed: changed, ink: best.ink, ground: best.ground, contrast: ratio(best.ink, best.ground), expected: Int(edge))
}

/// The focus ring after a real Tab key. Focus is put on the stop before `target` (AXFocused), a capture is taken, one Tab is sent
/// (the same key a person presses), a second capture is taken, and the target's frame is compared: a ring that never draws changes
/// no pixel (the 0-byte reading of `FocusRingDrawsTests`), a drawn one changes about a 2 pt ring of them at 3:1 or more.
func ringMode(_ t: Target) {
    let theme = t.theme
    guard let spec = t.scene.ring else {
        FileHandle.standardError.write(Data("scene \(t.scene.name) has no ring mode\n".utf8))
        exit(2)
    }
    guard NSApplication.shared.isFullKeyboardAccessEnabled else {
        unproven("ring", theme, "with Keyboard navigation off Tab cannot move focus to \"\(spec.target)\"; rerun after turning it on yourself")
        return
    }
    guard let start = t.control(spec.before), t.focus(start), let target = t.control(spec.target) else {
        unproven("ring", theme, "\"\(spec.before)\" took no focus, or \"\(spec.target)\" is not in the tree, so the ring could not be read")
        return
    }
    let frame = target.frame
    let before = capture(t, name: "\(t.scene.name)-ring-\(theme)-before")
    t.press(48)
    let held = t.focused
    let arrived = held?.name == spec.target || (held.map { holder($0).contains("AXHostingView") } ?? false)
    guard arrived else {
        unproven("ring", theme, "after Tab from \"\(spec.before)\" focus is on \"\(held.map { holder($0) } ?? "nothing")\", not \"\(spec.target)\"")
        return
    }
    let after = capture(t, name: "\(t.scene.name)-ring-\(theme)-after")
    let reading = ringReading(before: before, after: after, rect: frame)
    let need = reading.expected / 2
    check("ring", theme, "after Tab the focus ring is drawn on \"\(spec.target)\" (pixels of its frame that change, and their contrast)",
          "\(reading.changed) pixels change, ring ink \(hex(reading.ink)) on \(hex(reading.ground)) = \(f2(reading.contrast)):1",
          ">= \(need) pixels and >= 3:1", reading.changed >= need && reading.contrast >= 3)
    ringSingle(t, from: spec.before)
}

// MARK: One ring (glamor#194)

/// The short run (`check-window.sh --scene <name> --only-ring "<part>" [--only-ring "<part>" ...]`): only `ring-single`, only the
/// parts named in GLAMOR_ONLY_RING, one per line (every listed part when it is empty), from the scene's ring start.
func ringSingleMode(_ t: Target) {
    guard let spec = t.scene.ring else {
        FileHandle.standardError.write(Data("scene \(t.scene.name) has no ring mode\n".utf8))
        exit(2)
    }
    guard NSApplication.shared.isFullKeyboardAccessEnabled else {
        unproven("ring-single", t.theme, "with Keyboard navigation off Tab cannot walk the scene; rerun after turning it on yourself")
        return
    }
    let only = (ProcessInfo.processInfo.environment["GLAMOR_ONLY_RING"] ?? "").split(separator: "\n").map(String.init)
    ringSingle(t, from: spec.before, only: only.isEmpty ? nil : only)
}

/// `ring-single`: Tab walks the scene from `ring.before`; every listed part the walk reaches is captured before and after it takes
/// focus, and must show exactly one ring: nothing but G.focus (and its blend with the ground) changes, and nothing changes more
/// than 1 px outside the shape its ring may take. macOS's own square blue ring fails both.
/// With `only`, the walk reads those parts and no other (the short run, `--only-ring`).
func ringSingle(_ t: Target, from start: String, only: [String]? = nil) {
    let theme = t.theme
    let listed = t.scene.rings.filter { only?.contains($0.name) ?? true }
    for name in only ?? [] where !t.scene.rings.contains(where: { $0.name == name }) {
        check("ring-single", theme, "\"\(name)\" is a listed part of \(t.scene.name)", "not listed", "listed", false)
    }
    guard !listed.isEmpty else { return }
    guard let focus = focusInk(for: theme) else {
        unproven("ring-single", theme, "no ring colour for the mode \"\(theme)\", so the walk could not start"); return
    }
    guard let first = t.control(start), t.focus(first) else {
        unproven("ring-single", theme, "\"\(start)\" took no focus, so the walk could not start"); return
    }
    var left = Dictionary(uniqueKeysWithValues: listed.map { ($0.name, $0) })
    var before = capture(t, name: "\(t.scene.name)-ring-single-\(theme)-0")
    for step in 1...(t.scene.rings.count + t.controls.count + 4) where !left.isEmpty {
        t.press(48)
        let after = capture(t, name: "\(t.scene.name)-ring-single-\(theme)-\(step)")
        defer { before = after }
        guard let held = t.focused, let shape = left[held.name] else { continue }
        left[held.name] = nil
        let o = after.pixel(held.frame.origin), e = after.pixel(CGPoint(x: held.frame.maxX, y: held.frame.maxY))
        let frame = CGRect(x: CGFloat(o.x), y: CGFloat(o.y), width: CGFloat(e.x - o.x), height: CGFloat(e.y - o.y))
        let r = singleRingReading(before: before.grid, after: after.grid, frame: frame, scale: CGFloat(after.scale), shape: shape, focus: focus)
        check("ring-single", theme, "\"\(shape.name)\" shows exactly one ring: only G.focus changes, and only inside its shape (1 px)",
              "\(r.foreign) pixels not G.focus (e.g. \(hex(r.sample))), \(r.outside) pixels outside the shape",
              "<= \(foreignAllowance) and 0", r.foreign <= foreignAllowance && r.outside == 0)
    }
    for name in left.keys.sorted() {
        unproven("ring-single", theme, "Tab never reached \"\(name)\", so its ring was not read")
    }
}

/// Whether a focused row sits inside the window in the direction the list scrolls (vertical). Inclusive: a row whose bottom is the window's
/// bottom is inside; the tolerance is half a point, for the rounding of two frames that are read separately, so a point past it is outside.
/// Run 8 of v0.4.0 failed this on the sidebar's width handle: it is not a row of the scrolling list, and it straddles the window's trailing edge.
func insideVertically(_ frame: CGRect, window: CGRect, tolerance: CGFloat = 0.5) -> Bool {
    frame.minY >= window.minY - tolerance && frame.maxY <= window.maxY + tolerance
}

// MARK: Entry

// MARK: Pictures

/// The two numbers of Tests/GlamorTests/SnapshotBaseline.swift. This file is compiled by itself, so it keeps its own copy;
/// AppKitPictureTests pins that the two agree.
let pictureChannelTolerance = 8
let pictureDifferingShare = 0.002
/// Margin cropped off the window's content on the left, right and bottom (the window's rounded corners) and 2 pt off the top
/// (the line between title bar and content). The scene's own padding is 24 pt, so nothing drawn is cut.
let pictureInset = 12.0
let pictureTopInset = 2.0

/// 8 bit RGBA in sRGB, premultiplied, the form `Shot` and ImageIO give.
struct Picture {
    let width: Int, height: Int
    let rgba: [UInt8]

    func png() -> Data? {
        var bytes = rgba
        let image: CGImage? = bytes.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            return ctx.makeImage()
        }
        guard let image else { return nil }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest) ? data as Data : nil
    }

    static func read(_ url: URL) -> Picture? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        var data = [UInt8](repeating: 0, count: img.width * img.height * 4)
        data.withUnsafeMutableBytes { buf in
            let ctx = CGContext(data: buf.baseAddress, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        }
        return Picture(width: img.width, height: img.height, rgba: data)
    }
}

/// The window's content as a picture: the capture without the title bar, and without the outer margin.
func contentPicture(_ shot: Shot, content: CGSize) -> Picture {
    let windowHeight = Double(shot.height) / shot.scale
    let x0 = Int((pictureInset * shot.scale).rounded()), x1 = Int(((content.width - pictureInset) * shot.scale).rounded())
    let y0 = Int(((windowHeight - content.height + pictureTopInset) * shot.scale).rounded()), y1 = Int(((windowHeight - pictureInset) * shot.scale).rounded())
    let width = x1 - x0, height = y1 - y0
    var out = [UInt8](repeating: 0, count: width * height * 4)
    for y in 0..<height {
        let from = ((y0 + y) * shot.width + x0) * 4
        out.replaceSubrange((y * width * 4)..<((y + 1) * width * 4), with: shot.rgba[from..<(from + width * 4)])
    }
    return Picture(width: width, height: height, rgba: out)
}

/// How many pixels differ by more than the tolerance, the largest step, and the diff picture (red where they differ).
func comparePictures(_ new: Picture, _ old: Picture) -> (differing: Int, total: Int, worst: Int, diff: Picture) {
    var differing = 0, worst = 0
    var diff = [UInt8](repeating: 255, count: new.rgba.count)
    for pixel in 0..<(new.width * new.height) {
        var largest = 0
        for channel in 0..<4 { largest = max(largest, abs(Int(new.rgba[pixel * 4 + channel]) - Int(old.rgba[pixel * 4 + channel]))) }
        worst = max(worst, largest)
        let different = largest > pictureChannelTolerance
        if different { differing += 1 }
        diff[pixel * 4] = different ? 255 : 0; diff[pixel * 4 + 1] = 0; diff[pixel * 4 + 2] = 0
    }
    return (differing, new.width * new.height, worst, Picture(width: new.width, height: new.height, rgba: diff))
}

/// The share of a box's pixels that differ from its commonest colour (its ground) by more than the tolerance, the box shrunk by
/// `inset` points so the control's own outline is left out: what is left is the control's words and icons. A control drawn empty
/// (the `ImageRenderer` and unordered-window failure) is a flat box here and reads 0.
func drawnShare(_ shot: Shot, _ rect: CGRect, inset: Double = 6) -> Double {
    let box = rect.insetBy(dx: inset, dy: inset)
    let p = shot.pixel(box.origin), q = shot.pixel(CGPoint(x: box.maxX, y: box.maxY))
    // A box that reaches past the capture reads only what is inside it.
    let a = (x: max(p.x, 0), y: max(p.y, 0)), b = (x: min(q.x, shot.width), y: min(q.y, shot.height))
    guard b.x > a.x, b.y > a.y else { return 0 }
    var counts: [UInt32: Int] = [:]
    var cells: [(Int, Int, Int)] = []
    for y in a.y..<b.y { for x in a.x..<b.x {
        let i = (y * shot.width + x) * 4
        let c = (Int(shot.rgba[i]), Int(shot.rgba[i + 1]), Int(shot.rgba[i + 2]))
        cells.append(c)
        counts[UInt32(c.0 << 16 | c.1 << 8 | c.2), default: 0] += 1
    } }
    guard let top = counts.max(by: { $0.value < $1.value })?.key else { return 0 }
    let g = (Int(top >> 16), Int((top >> 8) & 255), Int(top & 255))
    let differing = cells.filter { max(abs($0.0 - g.0), abs($0.1 - g.1), abs($0.2 - g.2)) > pictureChannelTolerance }.count
    return Double(differing) / Double(cells.count)
}

func pictureMode(_ t: Target) {
    let theme = t.theme
    guard let spec = t.scene.picture else {
        FileHandle.standardError.write(Data("scene \(t.scene.name) has no picture mode\n".utf8))
        exit(2)
    }
    if ProcessInfo.processInfo.environment["GLAMOR_WINDOW_TREE"] == "1" { for line in treeLines(t.window) { emit("TREE\t\(line)") } }
    // Let the window settle (the scene clears its first responder after 0.4 s), then take two captures apart in time: a caret that
    // blinks or a control that is still animating makes them differ, and a picture that is not still is not a baseline.
    Thread.sleep(forTimeInterval: 1.0)
    let first = capture(t, name: "\(t.scene.name)-\(theme)-window")
    Thread.sleep(forTimeInterval: 0.7)
    let second = capture(t, name: "\(t.scene.name)-\(theme)-window-again")
    let one = contentPicture(first, content: spec.content), two = contentPicture(second, content: spec.content)
    note("picture", theme, "\(t.out.path)/\(t.scene.name)-\(theme)-window.png, window \(first.width)x\(first.height) px, scale \(f2(first.scale)), content \(one.width)x\(one.height) px")
    guard one.width == two.width, one.height == two.height else {
        check("picture-still", theme, "two captures 0.7 s apart have one size", "\(one.width)x\(one.height) and \(two.width)x\(two.height)", "equal", false); return
    }
    let still = comparePictures(one, two)
    check("picture-still", theme, "two captures 0.7 s apart", "\(still.differing) of \(still.total) pixels differ, largest step \(still.worst) of 255", "no pixel over \(pictureChannelTolerance) steps",
          still.differing == 0)

    // Each of the four controls must hold drawing, not one flat colour: the failure of an unordered window.
    for (name, find) in spec.controls {
        guard let frame = find(t) else {
            check("picture-drawn", theme, "\(name) is in the accessibility tree", "not found", "found", false); continue
        }
        let share = drawnShare(first, frame)
        check("picture-drawn", theme, "\(name) (\(frameText(frame))) holds drawing inside its outline", "\(f2(share * 100)) % of its pixels differ from its ground",
              ">= 1 %", share >= 0.01)
    }

    let file = SnapshotFile.url(scene: t.scene.name, theme: theme)
    guard let rendered = one.png() else {
        check("picture-baseline", theme, "the picture can be written as a PNG", "no", "yes", false); return
    }
    try? rendered.write(to: t.out.appendingPathComponent("\(t.scene.name)-\(theme).png"))
    if ProcessInfo.processInfo.environment["GLAMOR_WINDOW_RECORD"] == "1" {
        guard still.differing == 0 else {
            check("picture-baseline", theme, "a baseline is recorded only from a still picture", "not still", "still", false); return
        }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? rendered.write(to: file)
        note("picture-baseline", theme, "recorded \(file.path) (\(rendered.count) bytes): open it and look before you commit it")
        return
    }
    guard let old = Picture.read(file) else {
        check("picture-baseline", theme, "a stored baseline exists", "none at \(file.path)", "record it with GLAMOR_WINDOW_RECORD=1 scripts/check-window.sh", false); return
    }
    // A display with another pixel density gives another size: that cannot be compared and is not a change of the look.
    guard old.width == one.width, old.height == one.height else {
        unproven("picture-baseline", theme, "the picture is \(one.width)x\(one.height) px and the baseline \(old.width)x\(old.height) px (this display draws \(f2(first.scale)) px to a point): not compared; record on the display the gate runs on")
        return
    }
    let result = comparePictures(one, old)
    let share = Double(result.differing) / Double(result.total)
    let what = "\(t.scene.name) picture against \(file.lastPathComponent)"
    let value = "\(result.differing) of \(result.total) pixels differ (\(String(format: "%.3f", share * 100)) %), largest step \(result.worst) of 255"
    check("picture-baseline", theme, what, value, "<= \(pictureDifferingShare * 100) % of pixels over \(pictureChannelTolerance) steps", share <= pictureDifferingShare)
    if share > pictureDifferingShare {
        try? result.diff.png()?.write(to: t.out.appendingPathComponent("\(t.scene.name)-\(theme)-diff.png"))
        note("picture-baseline", theme, "the new picture and a diff (red where pixels differ) are in \(t.out.path): look at both before you decide whether it is a bug or the new look")
    }
}

enum SnapshotFile {
    /// Tests/GlamorTests/Baselines/mac-<scene>-<theme>.png, from the repository root the script runs in.
    static func url(scene: String, theme: String) -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Tests/GlamorTests/Baselines/mac-\(scene)-\(theme).png")
    }
}

let args = CommandLine.arguments
func sceneNamed(_ name: String?) -> SceneSpec {
    guard let spec = scenes[name ?? "components"] else {
        FileHandle.standardError.write(Data("unknown scene \"\(name ?? "")\"; the scenes are \(scenes.keys.sorted().joined(separator: ", "))\n".utf8))
        exit(2)
    }
    return spec
}
// Before any launch: the app that runs the script needs Accessibility (to read the window) and Screen Recording (to capture it).
// Without Accessibility the window is on screen but its accessibility tree is empty, so every launch reads as "did not appear".
if args.count == 2, args[1] == "trusted" {
    var missing: [String] = []
    if !AXIsProcessTrusted() { missing.append("Accessibility") }
    if !CGPreflightScreenCaptureAccess() { missing.append("Screen Recording") }
    if missing.isEmpty { exit(0) }
    FileHandle.standardError.write(Data("permission missing for the app that runs this script: \(missing.joined(separator: " and ")) (System Settings > Privacy & Security)\n".utf8))
    exit(2)
}
// Log only: when the readiness wait fails, print what the window's accessibility tree holds, so one more run shows why
// (window count, whether the window is listed, the role counts of every descendant and the first two levels).
if args.count == 3, args[1] == "dump", let pid = Int32(args[2]) {
    let app = AXUIElementCreateApplication(pid)
    let windows = attr(app, "AXWindows") as? [AXUIElement] ?? []
    let listed = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [])
        .contains { ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
    print("DUMP\twindows in the application: \(windows.count); a layer 0 window is on screen: \(listed)")
    for (i, w) in windows.enumerated() {
        let all = descendants(w)
        var counts: [String: Int] = [:]
        for e in all { counts[text(e, "AXRole"), default: 0] += 1 }
        let summary = counts.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        print("DUMP\twindow \(i): role \(text(w, "AXRole")), title \"\(text(w, "AXTitle"))\", \(all.count) descendants: \(summary)")
        for c in (attr(w, "AXChildren") as? [AXUIElement] ?? []).prefix(12) {
            let kids = (attr(c, "AXChildren") as? [AXUIElement] ?? [])
            let names = kids.prefix(8).map { "\(text($0, "AXRole")) \"\(text($0, "AXTitle"))\(text($0, "AXDescription"))\"" }.joined(separator: ", ")
            print("DUMP\t  level 1: \(text(c, "AXRole")) \"\(text(c, "AXTitle"))\" with \(kids.count) children: \(names)")
        }
    }
    exit(0)
}
if args.count >= 3, args.count <= 4, args[1] == "ready", let pid = Int32(args[2]) {
    let spec = sceneNamed(args.count == 4 ? args[3] : nil)
    let app = AXUIElementCreateApplication(pid)
    let window = (attr(app, "AXWindows") as? [AXUIElement])?.first
    let buttons = window.map { descendants($0).filter { text($0, "AXRole") == "AXButton" }.count } ?? 0
    let texts = window.map { descendants($0).filter { text($0, "AXRole") == "AXStaticText" && !spokenName($0).isEmpty }.count } ?? 0
    let listed = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [])
        .contains { ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
    exit(buttons >= spec.readyButtons && texts >= spec.readyTexts && listed ? 0 : 1)
}
guard args.count == 5 || args.count == 6, let pidValue = Int32(args[2]) else {
    FileHandle.standardError.write(Data("usage: windowcheck pixels|strings|keys|sheet|ring|ring-single|picture|shot <pid> <theme> <out-dir> [scene] | ready <pid> [scene]\n".utf8))
    exit(2)
}
guard AXIsProcessTrusted() else {
    FileHandle.standardError.write(Data("Accessibility permission is missing for the app that runs this script (System Settings > Privacy & Security > Accessibility)\n".utf8))
    exit(2)
}
let target = Target(pid: pidValue, theme: args[3], out: URL(fileURLWithPath: args[4]), scene: sceneNamed(args.count == 6 ? args[5] : nil))
try? FileManager.default.createDirectory(at: target.out, withIntermediateDirectories: true)
func run(_ mode: String, _ body: ((Target) -> Void)?) {
    guard let body else {
        FileHandle.standardError.write(Data("scene \(target.scene.name) has no \(mode) mode\n".utf8))
        exit(2)
    }
    body(target)
}
switch args[1] {
case "pixels": run("pixels", target.scene.pixels)
case "strings": stringsMode(target)
case "keys": keysMode(target)
case "ring": ringMode(target)
case "ring-single": ringSingleMode(target)
case "sheet": run("sheet", target.scene.sheet)
case "picture": pictureMode(target)
case "shot":
    // The whole window as it is now, saved as <theme>.png (the theme argument is the picture's name).
    let shot = capture(target, name: target.theme)
    note("shot", target.theme, "\(target.out.path)/\(target.theme).png, \(shot.width)x\(shot.height) px, scale \(f2(shot.scale))")
    // One CHECK line in every theme, so a copper picture run is not silent (the script fails a mode that prints none).
    check("picture", target.theme, "the whole window is saved", "\(shot.width)x\(shot.height) px", "a picture wider and taller than 0 px",
          shot.width > 0 && shot.height > 0)
    // A product theme draws no copper: the fill, edge, ring, progress and selection come from its own accent.
    if let accent = ProcessInfo.processInfo.environment["GLAMOR_ACCENT"], !accent.isEmpty, accent != "copper" {
        let hits = copperPixels(shot)
        check("no-copper", target.theme, "the \(accent) theme draws no copper accent value (deltaE OK 3 or more from each)",
              hits.count == 0 ? "0 pixels" : "\(hits.count) pixels, e.g. \(hits.sample)", "0 pixels", hits.count == 0)
    }
default: exit(2)
}
let tsvName = target.scene.name == "components" ? "\(args[1])-\(target.theme).tsv" : "\(target.scene.name)-\(args[1])-\(target.theme).tsv"
if !log.filter({ $0.hasPrefix("CHECK") || $0.hasPrefix("UNPROVEN") }).isEmpty {
    try? log.joined(separator: "\n").appending("\n").write(to: target.out.appendingPathComponent(tsvName), atomically: true, encoding: .utf8)
}
exit(failures == 0 ? 0 : 1)
