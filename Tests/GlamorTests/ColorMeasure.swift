#if os(macOS)
import AppKit
@testable import Glamor
import SwiftUI

/// A colour as the screen shows it in one of the four modes, and the WCAG contrast between two of them.
/// Every contrast test that loops the four modes measures through this one.
///
/// macOS will not make a high-contrast appearance by name: `NSAppearance(named: .accessibilityHighContrastAqua)`
/// gives plain Aqua back, so a colour resolved in it is the normal one. The Increase contrast modes therefore
/// set the gallery's debug flag (`IncreasedContrast.forced`) while they resolve, and put it back after.
/// Invariant for that shared flag: it is set and cleared inside one synchronous call on the main actor, so no
/// other main-actor test can resolve a colour in between. So a test that resolves a token colour must be `@MainActor`.
@MainActor
enum ColorMeasure {
    /// Light, dark, light with Increase contrast, dark with Increase contrast: (dark, high).
    nonisolated static let allModes = [(false, false), (true, false), (false, true), (true, true)]

    static func rgb(_ color: Color, dark: Bool, high: Bool) -> (Double, Double, Double) {
        var out = (0.0, 0.0, 0.0)
        let was = IncreasedContrast.forced
        IncreasedContrast.forced = high
        defer { IncreasedContrast.forced = was }
        NSAppearance(named: dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
            let c = NSColor(color).usingColorSpace(.sRGB)!
            out = (Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent))
        }
        return out
    }

    nonisolated static func luminance(_ c: (Double, Double, Double)) -> Double {
        func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.0) + 0.7152 * lin(c.1) + 0.0722 * lin(c.2)
    }

    static func ratio(_ a: Color, _ b: Color, dark: Bool, high: Bool) -> Double {
        let x = luminance(rgb(a, dark: dark, high: high)), y = luminance(rgb(b, dark: dark, high: high))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
#endif
