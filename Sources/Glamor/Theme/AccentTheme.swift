import SwiftUI

/// A product's own accent. Set it once at the app root with `.accentTheme(_:)`; every Glamor part reads the accent
/// family from it, in light and dark. Without it the accent is the Efolusi copper (`AccentTheme.copper`).
///
/// The family is derived as design-tokens derives `--accent` on the web (docs/consumers.md, "The accent family"):
/// each member is `oklch(from accent L calc(c * K) calc(h + N))` with design-tokens' numbers, worked out from the
/// light accent in light and from the dark accent in dark. The lightness is fixed, so the contrast does not depend
/// on the accent. The Increase contrast edge keeps the copper's fixed lightness in the accent's hue. The label on the fill is the copper's ink or the card colour, whichever reads better on the fill.
public struct AccentTheme: Equatable, Sendable {
    public typealias RGBA = GlamorTokens.RGBA
    public typealias ColorPair = GlamorTokens.ColorPair

    /// The accent fill in light and in dark.
    public let light: RGBA
    public let dark: RGBA
    /// The family, resolved once.
    public let family: Family

    /// The accent family as design-tokens names it. `subtleFg` is `G.accentFg`, `focus` is `G.focus`.
    public struct Family: Equatable, Sendable {
        public let fill, hover, pressed, subtle, subtleBorder, subtleFg, text, edge, focus, onFill: ColorPair
    }

    public init(light: RGBA, dark: RGBA) {
        self.light = light
        self.dark = dark
        family = light == Self.copperFill.light && dark == Self.copperFill.dark ? Self.copperFamily : Self.derive(light, dark)
    }

    /// The accent from two `#RRGGBB` strings. Nil when either is not six hex digits.
    public init?(lightHex: String, darkHex: String) {
        guard let l = Self.rgba(hex: lightHex), let d = Self.rgba(hex: darkHex) else { return nil }
        self.init(light: l, dark: d)
    }

    /// The Efolusi copper: design-tokens' resolved values, unchanged.
    public static let copper = AccentTheme(light: copperFill.light, dark: copperFill.dark)

    // MARK: Colours for views

    public var fill: Color { Color(family.fill) }
    public var hover: Color { Color(family.hover) }
    public var pressed: Color { Color(family.pressed) }
    public var subtle: Color { Color(family.subtle) }
    public var subtleFg: Color { Color(family.subtleFg) }
    public var text: Color { Color(family.text) }
    public var edge: Color { Color(family.edge) }
    public var focus: Color { Color(family.focus) }
    public var onFill: Color { Color(family.onFill) }
    /// The one mark of a chosen item (selected-marker).
    public var selectedMarker: Color { subtleFg }

    // MARK: Derivation

    private typealias T = GlamorTokens.Color
    private static let copperFill = T.accent
    private static let copperFamily = Family(
        fill: T.accent, hover: T.accentHover, pressed: T.accentActive, subtle: T.accentSubtle,
        subtleBorder: T.accentSubtleBorder, subtleFg: T.accentSubtleFg, text: T.accentText, edge: T.accentEdge,
        focus: T.focusRingColor, onFill: T.accentContrast)

    /// A member: a fixed lightness, or the accent's own moved by `step`; chroma times `k`; hue turned by `n` degrees.
    /// With `away`, the turn shrinks near the success hue: `n - clamp(0, h - away, n) + clamp(0, h - 148, n)`, as in design-tokens.
    struct Mix {
        var l: Double?; var step = 0.0; var k: Double; var n: Double; var away: Double? = nil

        /// The hue turn for an accent of hue `h`, in degrees.
        func turn(_ h: Double) -> Double {
            guard let away else { return n }
            func clamp(_ x: Double) -> Double { min(max(x, 0), n) }
            return n - clamp(h - away) + clamp(h - 148)
        }
    }

    /// design-tokens' tokens.json, accent family, v0.20.0. `nil` dark: the light mix applies in dark too.
    static let mixes: [(light: Mix, dark: Mix?)] = [
        (Mix(l: nil, step: 0.061, k: 0.87, n: 2), nil),                       // hover
        (Mix(l: nil, step: -0.049, k: 1.01, n: 0), nil),                      // active
        (Mix(l: 0.937, k: 0.37, n: 18, away: 99), Mix(l: 0.285, k: 0.43, n: -4)),      // subtle
        (Mix(l: 0.873, k: 0.64, n: 17, away: 100), Mix(l: 0.382, k: 0.66, n: -3)),      // subtle-border
        (Mix(l: 0.382, k: 0.68, n: 5), Mix(l: 0.873, k: 0.64, n: 17)),       // subtle-fg
        (Mix(l: 0.52, k: 1, n: 0), Mix(l: 0.78, k: 1, n: 0)),                // text
        (Mix(l: 0.57, k: 1.02, n: 6), Mix(l: nil, k: 1, n: 0)),              // edge; dark: the accent itself
        (Mix(l: 0.466, k: 0.85, n: 5), Mix(l: 0.764, k: 0.87, n: 2)),        // focus ring
    ]

    static func derive(_ light: RGBA, _ dark: RGBA) -> Family {
        let pairs = mixes.map { m in
            ColorPair(light: apply(m.light, to: light), dark: apply(m.dark ?? m.light, to: dark))
        }
        // Increase contrast: the edge at the copper's fixed Increase contrast lightness, with the copper's share of the
        // accent's chroma, in this accent's own hue. No copper value appears in another theme.
        let edge = ColorPair(light: pairs[6].light, dark: pairs[6].dark,
                             increasedLight: apply(increasedMix(T.accentEdge.increasedLight), to: light),
                             increasedDark: apply(increasedMix(T.accentEdge.increasedDark), to: dark))
        let fill = ColorPair(light: light, dark: dark)
        return Family(fill: fill, hover: pairs[0], pressed: pairs[1], subtle: pairs[2], subtleBorder: pairs[3],
                      subtleFg: pairs[4], text: pairs[5], edge: edge, focus: pairs[7],
                      onFill: ColorPair(light: label(on: light, dark: false), dark: label(on: dark, dark: true)))
    }

    /// A copper Increase contrast value as a mix of the accent: its lightness, its chroma as a share of the copper's,
    /// and no hue turn, so the result keeps the product's hue.
    static func increasedMix(_ copperValue: RGBA) -> Mix {
        let (L, C, _) = oklch(copperValue)
        return Mix(l: L, k: C / oklch(copperFill.light).1, n: 0)
    }

    /// The copper's ink or the card colour, whichever has more contrast on the fill.
    static func label(on fill: RGBA, dark: Bool) -> RGBA {
        let ink = dark ? T.accentContrast.dark : T.accentContrast.light
        let card = dark ? T.surfaceCard.dark : T.surfaceCard.light
        return contrast(ink, fill) >= contrast(card, fill) ? ink : card
    }

    static func apply(_ m: Mix, to c: RGBA) -> RGBA {
        let (L, C, H) = oklch(c)
        return rgba(oklchL: m.l ?? (L + m.step), c: C * m.k, h: (H + m.turn(H) + 360).truncatingRemainder(dividingBy: 360))
    }

    // MARK: Colour maths (the same as design-tokens scripts/build.mjs)

    /// WCAG 2 contrast ratio of two opaque colours.
    static func contrast(_ a: RGBA, _ b: RGBA) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    static func luminance(_ c: RGBA) -> Double {
        0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue)
    }

    private static func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    private static func gamma(_ c: Double) -> Double { c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055 }

    static func oklch(_ c: RGBA) -> (Double, Double, Double) {
        let (r, g, b) = (linear(c.red), linear(c.green), linear(c.blue))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        let L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s
        let a = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s
        let bb = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s
        let C = (a * a + bb * bb).squareRoot()
        let H = C < 1e-4 ? 0 : (atan2(bb, a) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
        return (L, C, H)
    }

    /// OKLCH to sRGB, clipped and rounded to 8 bits as design-tokens' hex is.
    static func rgba(oklchL L: Double, c C: Double, h H: Double) -> RGBA {
        let hr = H * .pi / 180
        let (a, b) = (C * cos(hr), C * sin(hr))
        let l = pow(L + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(L - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(L - 0.0894841775 * a - 1.291485548 * b, 3)
        let rgb = [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                   -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                   -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s]
            .map { (min(1, max(0, gamma($0))) * 255).rounded() / 255 }
        return RGBA(rgb[0], rgb[1], rgb[2], 1)
    }

    static func rgba(hex: String) -> RGBA? {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count == 6, h.allSatisfy(\.isHexDigit), let v = UInt32(h, radix: 16) else { return nil }
        return RGBA(Double(v >> 16 & 0xFF) / 255, Double(v >> 8 & 0xFF) / 255, Double(v & 0xFF) / 255, 1)
    }
}

public extension EnvironmentValues {
    /// The product's accent. Copper unless the app sets `.accentTheme(_:)`.
    @Entry var accentTheme: AccentTheme = .copper
}

public extension View {
    /// Sets the product's accent for this view and everything inside it. Call it once, at the app root.
    func accentTheme(_ theme: AccentTheme) -> some View { environment(\.accentTheme, theme) }
}

/// The capsule of `selectedMarker(_:)` in the product's accent.
struct SelectedMarkerCapsule: View {
    @Environment(\.accentTheme) private var accent
    var body: some View { Capsule().fill(accent.selectedMarker) }
}
