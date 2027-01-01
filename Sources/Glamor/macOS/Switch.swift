#if os(macOS)
import SwiftUI

/// A bare switch (ToggleCard is a card with one inside): a 28 by 16 capsule track with a 12 thumb 2 in from its edge (32 by 18 with a
/// 14 thumb at `.card`, ToggleCard's size). Off, the track is drawn as an unchecked Checkbox: a `field` fill inside a 1 pt
/// `controlEdge` outline, 3:1 on a card, so an off switch is still seen as a switch. On, it is the accent edge in light and the
/// accent fill (the primary button's) in dark, so on and off stay 2:1 or more apart in dark (`SwitchLook`). Under the pointer
/// the track takes a little of `text`. The thumb jumps: the card has no motion for it. Tab reaches it, Space flips it, and the focus
/// ring is the capsule's own. VoiceOver reads the system switch Toggle it stands for (AXCheckBox, subrole AXToggle: its name,
/// on or off, a press flips it).
public struct Switch: View {
    /// What VoiceOver names the switch. Words beside it are the caller's, hidden from VoiceOver since the switch says them.
    public let title: String
    @Binding public var isOn: Bool
    /// `.regular` for a bare switch, `.card` for the one in a ToggleCard.
    public let size: SwitchSize

    public var body: some View {
        Button { isOn.toggle() } label: { Color.clear }
            .buttonStyle(SwitchStyle(isOn: isOn, size: size))
            .focusFed()
            .accessibilityRepresentation { Toggle(title, isOn: $isOn) }
    }

    public init(title: String, isOn: Binding<Bool>, size: SwitchSize = .regular) {
        self.title = title
        self._isOn = isOn
        self.size = size
    }
}

/// How big a Switch is: `.regular` 28 by 16 (komando's Switch card), `.card` 32 by 18 (ToggleCard, the size the system small
/// switch had there before Glamor drew it).
public enum SwitchSize: Sendable {
    case regular, card
}

/// The colours of a Switch's track, as design-tokens pairs so they are tested without drawing.
enum SwitchLook {
    /// On: the accent edge in light (3:1 on a light card, where the fill is not), the accent fill in dark and dark Increase
    /// contrast, the primary button's fill, which stands 2:1 or more off the off track there.
    static func onTrack(_ accent: AccentTheme) -> GlamorTokens.ColorPair {
        let edge = accent.family.edge, fill = accent.family.fill
        return GlamorTokens.ColorPair(light: edge.light, dark: fill.dark,
                                      increasedLight: edge.increasedLight, increasedDark: fill.increasedDark)
    }
    /// Off: the inside of the track (a field, as an unchecked Checkbox).
    static let offFill = GlamorTokens.Color.surfaceSubtle
    /// Off: the 1 pt outline, 3:1 or more on a card.
    static let offEdge = GlamorTokens.Color.borderControl
}

/// komando's Switch card numbers (bundle.css `.k-switch`).
enum SwitchMetric {
    static let trackWidth: CGFloat = 28
    static let trackHeight: CGFloat = 16
    static let thumb: CGFloat = 12
    /// ToggleCard's switch: 32 by 18 with a 14 thumb, 2 in.
    static func track(_ size: SwitchSize) -> CGSize {
        size == .card ? CGSize(width: G.Height.control32, height: G.Height.switchCard) : CGSize(width: trackWidth, height: trackHeight)
    }
    static func thumb(_ size: SwitchSize) -> CGFloat { size == .card ? G.Height.switchCardThumb : thumb }
    /// How far the thumb sits from the leading edge: 2 off; on, 14 at `.regular` and 16 at `.card`.
    static func thumbOffset(on: Bool, size: SwitchSize = .regular) -> CGFloat { on ? track(size).width - thumb(size) - inset : inset }
    /// The gap between the track's edge and the thumb.
    static let inset: CGFloat = G.Space.s2
    /// The pointer finds a 28 high line, not only the 16 high track.
    static let hitHeight: CGFloat = G.Height.control28
    /// How much `text` the track takes under the pointer: 15% into the off track and 12% into the on one.
    static func hoverMix(on: Bool) -> Double { on ? 0.12 : 0.15 }
}

/// The look of a Switch, as a button style so the focus ring and the disabled state come from the Button.
private struct SwitchStyle: ButtonStyle {
    let isOn: Bool
    let size: SwitchSize
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        SwitchTrack(isOn: isOn, size: size, hover: hover)
            .frame(minHeight: SwitchMetric.hitHeight)
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : G.Opacity.disabled)
            .onHover { hover = $0 }
    }
}

/// The drawn switch: the track, the thumb and the focus ring. A button style draws it (`SwitchStyle`, and `LiveSwitch`'s), so the
/// ring follows the button's focus.
struct SwitchTrack: View {
    @Environment(\.accentTheme) private var accent
    @Environment(\.isEnabled) private var enabled
    let isOn: Bool
    let size: SwitchSize
    let hover: Bool

    var body: some View {
        Capsule()
            .fill(isOn ? Color(SwitchLook.onTrack(accent)) : Color(SwitchLook.offFill))
            .overlay { if !isOn { Capsule().strokeBorder(Color(SwitchLook.offEdge), lineWidth: G.Line.hair) } }
            .overlay { if hover && enabled { Capsule().fill(G.text.opacity(SwitchMetric.hoverMix(on: isOn))) } }
            .overlay(alignment: .leading) {
                Circle().fill(G.switchThumb)
                    .shadow(G.Shadow.thumb)
                    .frame(width: SwitchMetric.thumb(size), height: SwitchMetric.thumb(size))
                    .offset(x: SwitchMetric.thumbOffset(on: isOn, size: size))
            }
            .frame(width: SwitchMetric.track(size).width, height: SwitchMetric.track(size).height)
            .focusRingCapsule()
    }
}
#endif
