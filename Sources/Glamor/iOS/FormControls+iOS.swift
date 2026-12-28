#if os(iOS)
import SwiftUI

/// The top of a form, as on the Mac: a tile, 12 before the title and its optional line. On iOS the tile is 40 (the largest iOS tile)
/// and the text takes the iOS styles, so it grows with Dynamic Type; at the accessibility sizes the tile sits above the text.
public struct FormHeader: View {
    public let symbol: String
    public let tint: Color
    public let title: String
    /// None on an Edit page, where the form under it already says what the thing is.
    public let subtitle: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: G.Space.s12))
            : AnyLayout(HStackLayout(spacing: G.Space.s12))
        layout {
            IconTile(symbol: symbol, tint: tint, size: G.Tile.t40)
            VStack(alignment: .leading, spacing: G.Space.s2) {
                Text(title).font(G.title).foregroundStyle(G.text).accessibilityAddTraits(.isHeader)
                if let subtitle { Text(subtitle).font(G.body).foregroundStyle(G.text2) }
            }
        }
    }

    public init(symbol: String, tint: Color, title: String, subtitle: String? = nil) {
        self.symbol = symbol
        self.tint = tint
        self.title = title
        self.subtitle = subtitle
    }
}

/// The one mark of a protected item, as on the Mac: a small lock in the warning colour, alone. It grows with Dynamic Type and is its own
/// VoiceOver element, named "Protected" in the person's language or by the caller's sentence.
public struct ProtectedMark: View {
    /// What VoiceOver says.
    public let label: String

    public var body: some View {
        Image(systemName: "lock.fill").font(G.caption).foregroundStyle(G.warn)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }

    /// `label`: the caller's sentence; nil says "Protected" in the person's language.
    public init(label: String? = nil) {
        self.label = label ?? GlamorText.string(.protectedMark)
    }
}

/// A bare switch: the system switch, its on track tinted `accentEdge` (3:1 or more on a card, as on the Mac), its label hidden so the
/// caller's words beside it stay where the design puts them. VoiceOver reads the switch by `title`.
public struct Switch: View {
    @Environment(\.accentTheme) private var accent
    public let title: String
    @Binding public var isOn: Bool

    public var body: some View {
        Toggle(title, isOn: $isOn).toggleStyle(.switch).labelsHidden().tint(accent.edge)
    }

    public init(title: String, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }
}

/// A checkbox with its label, drawn as on the Mac: a 16 box of radius 4 (it grows with Dynamic Type), `field` with the control edge
/// when off, `accentEdge` with a check when on, 8 before the label. The whole row is the target, at least 44 high. VoiceOver reads it
/// as a toggle named by its label.
public struct Checkbox: View {
    @Environment(\.accentTheme) private var accent
    public let title: String
    @Binding public var isOn: Bool
    @Environment(\.isEnabled) private var enabled
    @ScaledMetric(relativeTo: .subheadline) private var box: CGFloat = 16

    public var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: G.Space.s8) {
                mark
                Text(title).font(G.body).foregroundStyle(enabled ? G.text : G.text3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: G.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusFed()
        .accessibilityRepresentation { Toggle(title, isOn: $isOn) }
    }

    private var mark: some View {
        let shape = RoundedRectangle(cornerRadius: G.Radius.r4, style: .continuous)
        return ZStack {
            shape.fill(isOn ? accent.edge : G.field)
            if !isOn { shape.strokeBorder(G.controlEdge, lineWidth: G.Line.hair) }
            if isOn { Image(systemName: "checkmark").font(G.captionStrong).foregroundStyle(G.onAccentEdge) }
        }
        .frame(width: box, height: box)
        .opacity(enabled ? 1 : G.Opacity.disabled)
    }

    public init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }
}
#endif
