import CoreGraphics

// The pixel logic of the window check's `ring-single` (glamor#194): "a focused control shows exactly one ring". It is pure,
// so the window check (compiled with this file) and WindowCheckRingSingleTests (through the link
// Tests/GlamorTests/RingSingleReading.swift) run the same code; the tests feed it synthetic pictures.

typealias Ink = (r: Double, g: Double, b: Double)

/// A picture read pixel by pixel: the window check wraps a capture, a test builds one from a function.
struct InkGrid {
    let width: Int, height: Int
    let px: (Int, Int) -> Ink
}

/// Where a focused part's one ring may draw: the part's accessibility frame grown by `reach` points, with corner radius
/// `radius` + `reach` (a capsule when `radius` is nil). A button: capsule, reach 4 (focus-offset 2 + line 2). A list row: its
/// own radius, reach 0 (the ring is inside).
/// A field gives `box` instead: the padding, in points, from its text frame (the accessibility frame) out to the box it sits in.
/// The ring is the box's own border, so it may draw on the box with the box's own `radius`. The text frame itself is left out:
/// the caret blinks in there, and no ring draws inside a field's text.
struct RingShape {
    let name: String
    var radius: CGFloat? = nil
    var reach: CGFloat = 4
    var box: (top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat)? = nil
}

/// What a focus change drew around one part.
struct SingleRingReading {
    /// Changed pixels that are neither Glamor's ring arriving (a blend of the old ground and G.focus within 10% in every
    /// channel) nor the previous part's ring leaving (the reverse blend): another ring's ink, such as macOS's blue one.
    let foreign: Int
    /// Changed pixels more than 1 px outside the shape the ring may take, the previous ring leaving left out.
    let outside: Int
    let sample: Ink
}

/// Anti-aliasing allowance: a few pixels where the ring's edge meets a neighbour's own edge.
let foreignAllowance = 4

/// Distance in pixels from `p` to a rounded rectangle (negative inside).
func roundedRectDistance(_ p: CGPoint, _ r: CGRect, radius: CGFloat) -> CGFloat {
    let k = min(radius, r.width / 2, r.height / 2)
    let qx = abs(p.x - r.midX) - (r.width / 2 - k), qy = abs(p.y - r.midY) - (r.height / 2 - k)
    let ox = max(qx, 0), oy = max(qy, 0)
    return (ox * ox + oy * oy).squareRoot() + min(max(qx, qy), 0) - k
}

/// True when `now` lies on the line from `was` to `focus` (an edge pixel of a ring is a blend of the two), within
/// `tolerance` in every channel. `isRingInk(now, over: was)` is a ring arriving; `isRingInk(was, over: now)` one leaving.
func isRingInk(_ now: Ink, over was: Ink, focus: Ink, tolerance: Double = 0.10) -> Bool {
    let d = (focus.r - was.r, focus.g - was.g, focus.b - was.b)
    let len = d.0 * d.0 + d.1 * d.1 + d.2 * d.2
    let t = len == 0 ? 1 : max(0, min(1, ((now.r - was.r) * d.0 + (now.g - was.g) * d.1 + (now.b - was.b) * d.2) / len))
    let blend = (was.r + t * d.0, was.g + t * d.1, was.b + t * d.2)
    return max(abs(now.r - blend.0), abs(now.g - blend.1), abs(now.b - blend.2)) <= tolerance
}

/// Reads `frame` (in pixels) grown by the ring's reach plus 8 pt, where macOS's square ring lands (about 3 pt out). A pixel
/// counts when it changed by more than 8% in any channel. The previous Tab stop's ring going back to the ground is a change
/// too; it is left out, so two neighbours (Save and Cancel, two segments) do not fail each other.
func singleRingReading(before: InkGrid, after: InkGrid, frame: CGRect, scale: CGFloat, shape: RingShape, focus: Ink) -> SingleRingReading {
    let allowed: CGRect, radius: CGFloat
    var text = CGRect.null
    if let box = shape.box {
        allowed = CGRect(x: frame.minX - box.leading * scale, y: frame.minY - box.top * scale,
                         width: frame.width + (box.leading + box.trailing) * scale, height: frame.height + (box.top + box.bottom) * scale)
        radius = (shape.radius ?? 0) * scale
        text = frame.insetBy(dx: -2 * scale, dy: -2 * scale)   // the caret, which may sit a point before the frame
    } else {
        allowed = frame.insetBy(dx: -shape.reach * scale, dy: -shape.reach * scale)
        radius = shape.radius.map { ($0 + shape.reach) * scale } ?? min(allowed.width, allowed.height) / 2
    }
    let scan = allowed.insetBy(dx: -8 * scale, dy: -8 * scale)
    var foreign = 0, outside = 0
    var sample: Ink = (0, 0, 0)
    let maxY = min(Int(scan.maxY.rounded(.up)), min(before.height, after.height))
    let maxX = min(Int(scan.maxX.rounded(.up)), min(before.width, after.width))
    let minY = max(Int(scan.minY), 0), minX = max(Int(scan.minX), 0)
    guard minY < maxY, minX < maxX else { return SingleRingReading(foreign: 0, outside: 0, sample: sample) }
    for y in minY..<maxY {
        for x in minX..<maxX {
            let was = before.px(x, y), now = after.px(x, y)
            guard max(abs(was.r - now.r), abs(was.g - now.g), abs(was.b - now.b)) > 0.08 else { continue }
            if isRingInk(was, over: now, focus: focus) { continue }   // the previous part's ring leaving
            if text.contains(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)) { continue }   // a field's caret
            if roundedRectDistance(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5), allowed, radius: radius) > 1 { outside += 1 }
            if !isRingInk(now, over: was, focus: focus) { foreign += 1; sample = now }
        }
    }
    return SingleRingReading(foreign: foreign, outside: outside, sample: sample)
}
