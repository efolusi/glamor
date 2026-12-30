#if os(macOS)
import SwiftUI

// Keyboard focus (WCAG 2.4.7, design system: focus, focus-offset). With Keyboard navigation on, Tab moves
// through the buttons, and the focused one draws a 2-pt `focus` ring 2 outside its shape. A focused control shows exactly one
// ring: macOS's own (square, blue) is switched off on the focusable view itself, the `Button` (`focusFed()`, `revealWhenFocused()`)
// or the view `focusRing` sits on. `.focusEffectDisabled()` inside a ButtonStyle reaches only the label, never the button, so
// there it switches nothing off (glamor#194).

public struct FocusRing: ViewModifier {
    @Environment(\.accentTheme) private var accent
    @Environment(\.isFocused) private var environmentFocused
    @Environment(\.fedFocus) private var fedFocus
    public let radius: CGFloat
    /// Set by a control that tracks its own focus with @FocusState (a Menu, which no ButtonStyle reaches).
    /// Otherwise the ring follows the focus of the view it sits in.
    public var isFocused: Bool?
    public var capsule: Bool = false
    /// A list row draws its ring inside, on the ListRow highlight's own shape (G.Row.radius): outside, a
    /// CardList's clip and the next row would cut it.
    public var inside: Bool = false
    /// How far an inside ring sits in from the shape's edges. A ring at a table's edge with `inset` G.Line.focusOffset and radius
    /// G.Radius.r8 stays clear of a card's 12-pt corner clip (RingInsideClipTests).
    var inset: CGFloat = 0

    public func body(content: Content) -> some View {
        content
            .overlay {
                if isFocused ?? (environmentFocused || fedFocus) {
                    Group {
                        if inside {
                            RoundedRectangle(cornerRadius: radius > 0 ? radius : G.Row.radius, style: .continuous)
                                .strokeBorder(accent.focus, lineWidth: G.Line.strong)
                        } else if capsule { Capsule().strokeBorder(accent.focus, lineWidth: G.Line.strong) }
                        else {
                            RoundedRectangle(cornerRadius: radius + G.Line.focusOffset + G.Line.strong, style: .continuous)
                                .strokeBorder(accent.focus, lineWidth: G.Line.strong)
                        }
                    }
                    .padding(inside ? inset : -(G.Line.focusOffset + G.Line.strong))
                    .allowsHitTesting(false)
                }
            }
            .focusEffectDisabled()
    }

    public init(radius: CGFloat, capsule: Bool = false, inside: Bool = false, isFocused: Bool? = nil) {
        self.radius = radius
        self.capsule = capsule
        self.inside = inside
        self.isFocused = isFocused
    }
}

public extension View {
    /// The keyboard focus ring for a control whose shape has corner radius `radius`.
    func focusRing(_ radius: CGFloat) -> some View { modifier(FocusRing(radius: radius)) }
    /// The ring for a control that tracks its own focus, such as a Menu: pair it with `.focused(_:)`.
    func focusRing(_ radius: CGFloat, isFocused: Bool) -> some View { modifier(FocusRing(radius: radius, isFocused: isFocused)) }
    func focusRingCapsule() -> some View { modifier(FocusRing(radius: 0, capsule: true)) }
    /// The capsule ring for a control that tracks its own focus, such as a Menu: pair it with `.focused(_:)`.
    func focusRingCapsule(isFocused: Bool) -> some View { modifier(FocusRing(radius: 0, capsule: true, isFocused: isFocused)) }
    /// The ring inside a list row, on its highlight's shape (a host, connection or job row).
    /// `radius` is the shape's own corner radius when it is not a row's (a card's 12); without it the ring has the row's.
    func focusRingInside(radius: CGFloat = 0) -> some View { modifier(FocusRing(radius: radius, inside: true)) }
}

// MARK: Focus fed to a ButtonStyle

private struct FedFocusKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True while the `Button` this is set outside of holds keyboard focus, set by `focusFed()`. `@Environment(\.isFocused)` stays
    /// false for a view drawn by a custom `ButtonStyle` (a render with the button focused changed no pixel), so a ring drawn in a
    /// style reads this as well.
    var fedFocus: Bool {
        get { self[FedFocusKey.self] }
        set { self[FedFocusKey.self] = newValue }
    }
}

/// Reads the button's focus with `@FocusState`, which is true when the button has keyboard focus, and feeds it to the ring its
/// style draws. It sits on the `Button`, so it is also where the system ring is switched off.
struct FocusFed: ViewModifier {
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content.focused($isFocused).environment(\.fedFocus, isFocused).focusEffectDisabled()
    }
}

public extension View {
    /// Goes on a `Button` whose own custom `ButtonStyle` draws `focusRing`: without it the ring never draws, because a style cannot
    /// read the focus of the button it styles. Glamor's looks (`primaryButton()` and the rest) apply it themselves.
    func focusFed() -> some View { modifier(FocusFed()) }
}

/// `.plain` with the focus ring: for buttons whose label draws its own shape (rows, cards, tabs). Nothing fades
/// on press; a label that draws a fill reads `buttonPressed` (PressedReader) and takes G.Hover.pressed.
struct PlainFocusStyle: ButtonStyle {
    var radius: CGFloat = G.Radius.r8
    var inside: Bool = false
    var inset: CGFloat = 0
    func makeBody(configuration: Configuration) -> some View {
        var ring = FocusRing(radius: radius, inside: inside)
        ring.inset = inset
        return configuration.label
            .environment(\.buttonPressed, configuration.isPressed)
            .modifier(ring)
    }

    init(radius: CGFloat = G.Radius.r8, inside: Bool = false, inset: CGFloat = 0) {
        self.radius = radius
        self.inside = inside
        self.inset = inset
    }
}

public extension View {
    /// `.plain`, plus the keyboard focus ring around a shape of corner radius `radius`, fed the button's focus.
    func plainFocusButton(_ radius: CGFloat = G.Radius.r8) -> some View {
        buttonStyle(PlainFocusStyle(radius: radius)).focusFed()
    }

    /// `.plain` for a row's button in a card (Hosts, Connections, Jobs): the ring on the row highlight's shape.
    func plainFocusRowButton() -> some View {
        buttonStyle(PlainFocusStyle(inside: true)).focusFed()
    }
}

extension View {
    /// `.plain` with the ring inside the button, `G.Line.focusOffset` in from its edges: for a button at the edge of a clipped
    /// container (a DataTable header in a card), where a ring outside would be cut.
    func plainFocusInsideButton(_ radius: CGFloat = G.Radius.r8) -> some View {
        buttonStyle(PlainFocusStyle(radius: radius, inside: true, inset: G.Line.focusOffset)).focusFed()
    }
}

// MARK: Selection (design system: selected-marker)

public extension View {
    /// A selected list row: a capsule in `selectedMarker`, G.Row.markerWidth wide and G.Row.markerHeight of
    /// the row's height, centred, G.Row.markerInset in from the leading edge. The fill alone is faint;
    /// the capsule is 3:1 or more on every fill it sits on (ContrastTests). With a `height` the capsule is that tall and
    /// starts `top` from the row's top instead: the rail's, which sits beside the glyph and ends above the title.
    func selectedMarker(_ on: Bool, height: CGFloat? = nil, top: CGFloat = 0) -> some View {
        overlay(alignment: .leading) {
            if on {
                GeometryReader { row in
                    SelectedMarkerCapsule()
                        .frame(width: G.Row.markerWidth, height: height ?? row.size.height * G.Row.markerHeight)
                        .frame(maxHeight: .infinity, alignment: height == nil ? .center : .top)
                        .padding(.top, height == nil ? 0 : top)
                        .padding(.leading, G.Row.markerInset)
                }
                .accessibilityHidden(true)
            }
        }
    }
}
#endif
