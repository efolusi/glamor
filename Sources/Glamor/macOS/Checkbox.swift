#if os(macOS)
import SwiftUI

/// What one checkbox looks like in one state, as numbers and roles (komando's Checkbox card, `.k-check`). The view only maps these
/// to G colours, so the states are tested without drawing.
struct CheckboxLook: Equatable {
    /// What the box is filled with: `field`, the panel's hover under the pointer, `accentEdge` when on.
    enum Fill: Equatable { case field, hover, accent }

    let on: Bool
    let hover: Bool
    let enabled: Bool
    /// The product's accent: the box that is on is its edge colour.
    var accent: AccentTheme = .copper

    /// The box: 16 square, radius 4.
    static let box = G.Height.control16
    static let radius = G.Radius.r4
    /// Between the box and its label.
    static let gap = G.Space.s8
    /// The check on the copper box.
    static let mark = G.onAccentEdge
    /// The row is at least this high (the card's hit area).
    static let hitArea = G.Height.control24
    /// The focus ring around the box: its line and its gap on every side. It stays inside `hitArea`.
    static let ringOuter = box + 2 * (G.Line.focusOffset + G.Line.strong)

    /// Hover never changes a box that is on, and a disabled box ignores the pointer.
    var fill: Fill { on ? .accent : (hover && enabled ? .hover : .field) }
    /// The 1 pt `controlEdge` only on a box that is off; a box that is on has the copper fill instead.
    var showsEdge: Bool { !on }
    /// The check is drawn whenever the box is on: on is never told by colour alone.
    var showsMark: Bool { on }
    /// A disabled box fades as a disabled primary button does.
    var opacity: Double { enabled ? 1 : G.Opacity.disabled }

    var fillColor: Color {
        switch fill {
        case .field: G.field
        case .hover: G.Hover.onPanel
        case .accent: accent.edge
        }
    }
}

/// A checkbox with its label: a 16 box of radius 4, 8 before the label in `body`, in a row at least 24 high; the label is part of the
/// target. Space and Tab work as on a button; keyboard focus draws the ring around the box. VoiceOver reads the system checkbox (its
/// label, its value, a press flips it).
public struct Checkbox: View {
    public let title: String
    @Binding public var isOn: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accentTheme) private var accent
    @State private var hover = false

    public var body: some View {
        let look = CheckboxLook(on: isOn, hover: hover, enabled: enabled, accent: accent)
        Button { isOn.toggle() } label: {
            HStack(alignment: .top, spacing: CheckboxLook.gap) {
                box(look).frame(height: G.Height.line16)   // centred on the label's first line
                Text(title)
                    .textStyle(.body)
                    .foregroundStyle(enabled ? G.text : G.text3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: CheckboxLook.hitArea)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheckboxPressStyle())
        .focusFed()
        .onHover { hover = $0 }
        .accessibilityRepresentation { Toggle(title, isOn: $isOn).toggleStyle(.checkbox) }
    }

    private func box(_ look: CheckboxLook) -> some View {
        let shape = RoundedRectangle(cornerRadius: CheckboxLook.radius, style: .continuous)
        return ZStack {
            shape.fill(look.fillColor)
            if look.showsEdge { shape.strokeBorder(G.controlEdge, lineWidth: G.Line.hair) }
            if look.showsMark {
                Image(systemName: "checkmark").icon(G.Icon.sm, weight: .bold).foregroundStyle(CheckboxLook.mark)
            }
        }
        .frame(width: CheckboxLook.box, height: CheckboxLook.box)
        .opacity(look.opacity)
        .focusRing(CheckboxLook.radius)   // fed the button's focus by `focusFed()`, around the box only
    }

    public init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }
}

/// A button that draws only its label: nothing fades on press (the box and the label draw their own states).
private struct CheckboxPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}
#endif
