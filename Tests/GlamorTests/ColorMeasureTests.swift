#if os(macOS)
@testable import Glamor
import SwiftUI
import Testing

/// ColorMeasure must give the colour the screen shows in each of the four modes. Muted text has its own
/// Increase contrast values (Generated/GlamorTokens.swift), so it tells a real IC reading from a plain light or dark one.
@MainActor
struct ColorMeasureTests {
    // Hand-copied from Sources/Glamor/Generated/GlamorTokens.swift (design-tokens textMuted): light, dark, increased light, increased dark (red channel).
    @Test(arguments: [(false, false, 0.4196), (true, false, 0.6588), (false, true, 0.3529), (true, true, 0.8118)])
    func eachModeGivesItsOwnTokenValue(dark: Bool, high: Bool, red: Double) {
        let got = ColorMeasure.rgb(G.text3, dark: dark, high: high)
        #expect(abs(got.0 - red) < 0.002, "dark=\(dark) high=\(high) got \(got.0)")
    }

    @Test func measuringIncreaseContrastLeavesTheNextPlainReadingPlain() {
        _ = ColorMeasure.rgb(G.text3, dark: false, high: true)
        #expect(abs(ColorMeasure.rgb(G.text3, dark: false, high: false).0 - 0.4196) < 0.002)
    }
}
#endif
