#if os(macOS)
import SwiftUI

// MARK: Buttons: 32 standard, 28 compact (toolbars, cards, table rows)

/// The size of a button: compact when asked, or under `.controlSize(.small)`.
private struct ButtonMetrics {
    let compact: Bool
    init(_ compact: Bool, _ controlSize: ControlSize) {
        self.compact = compact || controlSize == .small || controlSize == .mini
    }
    var height: CGFloat { compact ? G.Height.control28 : G.Height.control32 }
    /// The symbol beside a button's title is 12 at both sizes (design system: Button).
    var icon: CGFloat { G.Icon.sm }
}

/// A Label inside a button: the icon on the icon scale, `G.Space.labelIcon` before its title.
public struct ButtonLabelStyle: LabelStyle {
    public var icon: CGFloat
    public var weight: Font.Weight
    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: G.Space.labelIcon) {
            configuration.icon.font(.system(size: G.Icon.point(icon), weight: weight))
            configuration.title
        }
    }

    public init(icon: CGFloat, weight: Font.Weight) {
        self.icon = icon
        self.weight = weight
    }
}

/// "⌘N": a 16-point badge with the shortcut in `small`.
public struct ShortcutBadge: View {
    public let text: String
    public var onPrimary: Bool = false
    public var body: some View {
        Text(text).textStyle(.small)
            .padding(.horizontal, G.Space.s4)
            .frame(height: G.Height.control16)
            .background(onPrimary ? G.onAccent.opacity(G.Opacity.kbd) : .clear, in: RoundedRectangle(cornerRadius: G.Radius.r4))
            .overlay {
                if !onPrimary { RoundedRectangle(cornerRadius: G.Radius.r4).strokeBorder(G.border) }
            }
    }

    public init(text: String, onPrimary: Bool = false) {
        self.text = text
        self.onPrimary = onPrimary
    }
}

/// The main button: a copper fill with an ink label and a 1px `accentEdge` rim (the fill alone is 2.7:1 on a card in
/// light), with an optional shortcut badge.
struct PrimaryButtonStyle: ButtonStyle {
    var shortcut: String? = nil
    var wide: Bool = false
    var compact: Bool = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlSize) private var controlSize
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        let m = ButtonMetrics(compact, controlSize)
        // primary at rest, then primaryHover and primaryPressed (opaque, so the ground never shows through);
        // 30% when disabled, with its own label colour: ink on that fill is 1.7 to 2.0:1 in dark (GL28), `text3` is not.
        let fill: Color = !enabled ? G.accent.opacity(G.Opacity.disabled)
            : (configuration.isPressed ? G.accentPressed : (hover ? G.accentHover : G.accent))
        HStack(spacing: G.Space.s8) {
            configuration.label.lineLimit(1)
            if let shortcut { ShortcutBadge(text: shortcut, onPrimary: true) }
        }
        .textStyle(.bodyStrong)
        .labelStyle(ButtonLabelStyle(icon: m.icon, weight: .semibold))
        .foregroundStyle(enabled ? G.onAccent : G.text3)
        .padding(.horizontal, G.Space.s12)
        .frame(height: m.height)
        .frame(maxWidth: wide ? .infinity : nil)
        .background(fill, in: G.controlShape)
        // The rim is the shape's 3:1 edge on a light ground; in dark it is the fill's own colour. It fades with the fill.
        .overlay(G.controlShape
            .strokeBorder(G.accentEdge.opacity(enabled ? 1 : G.Opacity.disabled), lineWidth: G.Line.hair))
        // The secondary's shadow: a bigger one made the primary look taller beside it (EmptyState review).
        .shadow(enabled ? G.Shadow.control : G.Shadow.none)
        .focusRingCapsule()
        .onHover { hover = $0 }
    }

    init(shortcut: String? = nil, wide: Bool = false, compact: Bool = false) {
        self.shortcut = shortcut
        self.wide = wide
        self.compact = compact
    }
}

/// A white raised button with a hairline border, as for "Update now".
struct SecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlSize) private var controlSize
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        let m = ButtonMetrics(compact, controlSize)
        configuration.label
            .lineLimit(1)
            .textStyle(.bodyMedium)
            .labelStyle(ButtonLabelStyle(icon: m.icon, weight: .medium))
            // A destructive one (Remove…) keeps the secondary frame with danger text (PageEditTarget).
            .foregroundStyle(!enabled ? G.text3 : configuration.role == .destructive ? G.danger : G.text)
            .padding(.horizontal, G.Space.s12)
            .frame(height: m.height)
            // card, cardHover under the pointer, G.Hover.pressed while pressed. A destructive one hovers the same.
            .background(configuration.isPressed ? G.Hover.pressed : (hover ? G.cardHover : G.card),
                        in: G.controlShape)
            .overlay(G.controlShape.strokeBorder(G.border))
            .shadow(G.Shadow.control)
            .focusRingCapsule()
            .onHover { hover = $0 }
    }

    init(compact: Bool = false) {
        self.compact = compact
    }
}

/// The destructive action, beside the primary ("Deny waiver", "Delete host"): a `danger` fill with `onDanger` words, 32 high
/// (28 compact), `dangerHover` under the pointer and while pressed, 30% when disabled with `text3` words, as the primary fades.
/// A secondary button with `role: .destructive` stays the quieter choice (danger words on a card) where the action is not the main one.
struct DestructiveButtonStyle: ButtonStyle {
    var compact: Bool = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlSize) private var controlSize
    @State private var hover = false

    /// Which fill the button shows.
    enum Fill: Equatable { case rest, hover, disabled }

    /// The fill for a state: disabled wins, then the pointer or a press.
    static func fill(enabled: Bool, hover: Bool, pressed: Bool) -> Fill {
        !enabled ? .disabled : (hover || pressed ? .hover : .rest)
    }

    func makeBody(configuration: Configuration) -> some View {
        let m = ButtonMetrics(compact, controlSize)
        let fill: Color = switch Self.fill(enabled: enabled, hover: hover, pressed: configuration.isPressed) {
        case .rest: G.danger
        case .hover: G.dangerHover
        case .disabled: G.danger.opacity(G.Opacity.disabled)
        }
        configuration.label
            .lineLimit(1)
            .textStyle(.bodyStrong)
            .labelStyle(ButtonLabelStyle(icon: m.icon, weight: .semibold))
            .foregroundStyle(enabled ? G.onDanger : G.text3)
            .padding(.horizontal, G.Space.s12)
            .frame(height: m.height)
            .background(fill, in: G.controlShape)
            .shadow(enabled ? G.Shadow.control : G.Shadow.none)
            .focusRingCapsule()
            .onHover { hover = $0 }
    }

    init(compact: Bool = false) {
        self.compact = compact
    }
}

/// Text that gains a fill under the pointer, in a capsule. `square` makes an icon-only button as wide as it is
/// high, so a circle; `size` sets that side (24 inside rows); `wide` fills the width, as a menu row, and a menu row
/// keeps the row's rounded corner (r8, r6 when compact) instead of the capsule.
struct GhostButtonStyle: ButtonStyle {
    var compact: Bool = false
    var square: Bool = false
    var size: CGFloat? = nil
    var wide: Bool = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.hoverGround) private var ground
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        let m = ButtonMetrics(compact || square, controlSize)
        // Disabled: text3 and no fill. Under the pointer: the ground's hover fill. Pressed: G.Hover.pressed.
        let active = enabled && (hover || configuration.isPressed)
        let fill: Color = !enabled ? .clear : G.Hover.item(hover: hover, pressed: configuration.isPressed, on: ground)
        let height = size ?? m.height
        let rowRadius = Self.rowRadius(height: height)
        let shape = Self.shape(wide: wide, height: height)
        // Only an icon-only square of 28 or more draws its symbol at 16.
        let icon = square && height >= G.Height.control28 ? G.Icon.md : m.icon
        configuration.label
            .lineLimit(1)
            .textStyle(.body)
            .labelStyle(ButtonLabelStyle(icon: icon, weight: .regular))
            .foregroundStyle(!enabled ? G.text3 : (active ? G.text : G.text2))
            .padding(.horizontal, square ? 0 : G.Space.s8)
            .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
            .frame(width: square ? height : nil, height: height)
            .background(fill, in: shape)
            .contentShape(shape)
            .modifier(FocusRing(radius: rowRadius, capsule: !wide))
            .onHover { hover = $0 }
    }

    /// A menu row's corner: r8, r6 when the row is 28 or lower.
    static func rowRadius(height: CGFloat) -> CGFloat { height > G.Height.control28 ? G.Radius.r8 : G.Radius.r6 }

    /// The shape its fill, hit area and ring share: the control shape, or the row's rounded corner when `wide`.
    static func shape(wide: Bool, height: CGFloat) -> AnyShape {
        wide ? AnyShape(RoundedRectangle(cornerRadius: rowRadius(height: height), style: .continuous)) : AnyShape(G.controlShape)
    }

    init(compact: Bool = false, square: Bool = false, size: CGFloat? = nil, wide: Bool = false) {
        self.compact = compact
        self.square = square
        self.size = size
        self.wide = wide
    }
}

// The button looks are `internal`: a `ButtonStyle` cannot read the keyboard focus of the `Button` it styles, so one that draws a
// focus ring needs the button fed its focus (`focusFed()`), and an app that applied the style itself would get no ring.
// These modifiers apply the style and the feed together; `FocusRingDrawsTests` renders each with focus.
public extension View {
    /// The main action: the owl's copper capsule, 32 high (28 with `compact` or `.controlSize(.small)`), with an optional shortcut badge.
    func primaryButton(shortcut: String? = nil, wide: Bool = false, compact: Bool = false) -> some View {
        buttonStyle(PrimaryButtonStyle(shortcut: shortcut, wide: wide, compact: compact)).focusFed()
    }

    /// A raised card capsule with a hairline, for the action beside the main one.
    func secondaryButton(compact: Bool = false) -> some View {
        buttonStyle(SecondaryButtonStyle(compact: compact)).focusFed()
    }

    /// The destructive action: a danger capsule, 32 high (28 with `compact` or `.controlSize(.small)`).
    func destructiveButton(compact: Bool = false) -> some View {
        buttonStyle(DestructiveButtonStyle(compact: compact)).focusFed()
    }

    /// Text that gains a fill under the pointer. `square` is an icon-only circle of `size`; `wide` is a menu row.
    func ghostButton(compact: Bool = false, square: Bool = false, size: CGFloat? = nil, wide: Bool = false) -> some View {
        buttonStyle(GhostButtonStyle(compact: compact, square: square, size: size, wide: wide)).focusFed()
    }

    /// `glassMainAction` with the solid primary button as the fallback (below macOS 26, Reduce Transparency, Increase Contrast).
    func glassMainAction() -> some View { glassMainAction(fallback: PrimaryButtonStyle()) }

    /// `glassButton` with the secondary button as the fallback.
    func glassButton(compact: Bool = false) -> some View { glassButton(fallback: SecondaryButtonStyle(compact: compact)) }
}
#endif
