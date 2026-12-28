#if os(macOS)
import SwiftUI

/// A bare switch (ToggleCard is a card with one inside): a 28 by 16 capsule track with a 12 thumb 2 in from its edge. Off, the track
/// is `controlEdge` (3:1 on a card and a field, so an off switch is still seen as a switch); on, it is `accentEdge`. Under the pointer
/// the track takes a little of `text`. The thumb jumps: the card has no motion for it. Tab reaches it, Space flips it, and the focus
/// ring is the capsule's own. VoiceOver reads the system Toggle it stands for (its name, on or off, a press flips it).
public struct Switch: View {
    /// What VoiceOver names the switch. Words beside it are the caller's, hidden from VoiceOver since the switch says them.
    public let title: String
    @Binding public var isOn: Bool

    /// `focusFed()` sits outside `accessibilityRepresentation`: inside it, the focus and the system ring's switch-off sat on the
    /// Button while macOS gave keyboard focus to the view the representation stands for, so the system ring drew and Glamor's
    /// never did (glamor#194).
    public var body: some View {
        Button { isOn.toggle() } label: { Color.clear }
            .buttonStyle(SwitchStyle(isOn: isOn))
            .accessibilityRepresentation { Toggle(title, isOn: $isOn) }
            .focusFed()   // outside the representation, see `body`
    }

    public init(title: String, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }
}

/// komando's Switch card numbers (bundle.css `.k-switch`).
enum SwitchMetric {
    static let trackWidth: CGFloat = 28
    static let trackHeight: CGFloat = 16
    static let thumb: CGFloat = 12
    /// The gap between the track's edge and the thumb.
    static let inset: CGFloat = G.Space.s2
    /// How far the thumb sits from the leading edge: 2 off, 14 on.
    static func thumbOffset(on: Bool) -> CGFloat { on ? trackWidth - thumb - inset : inset }
    /// The pointer finds a 28 high line, not only the 16 high track.
    static let hitHeight: CGFloat = G.Height.control28
    /// How much `text` the track takes under the pointer: 15% into the off track and 12% into the on one.
    static func hoverMix(on: Bool) -> Double { on ? 0.12 : 0.15 }
}

/// The look of a Switch, as a button style so the focus ring and the disabled state come from the Button.
private struct SwitchStyle: ButtonStyle {
    let isOn: Bool
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        Capsule()
            .fill(isOn ? G.accentEdge : G.controlEdge)
            .overlay { if hover && enabled { Capsule().fill(G.text.opacity(SwitchMetric.hoverMix(on: isOn))) } }
            .overlay(alignment: .leading) {
                Circle().fill(G.switchThumb)
                    .shadow(G.Shadow.thumb)
                    .frame(width: SwitchMetric.thumb, height: SwitchMetric.thumb)
                    .offset(x: SwitchMetric.thumbOffset(on: isOn))
            }
            .frame(width: SwitchMetric.trackWidth, height: SwitchMetric.trackHeight)
            .focusRingCapsule()
            .frame(minHeight: SwitchMetric.hitHeight)
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : G.Opacity.disabled)
            .onHover { hover = $0 }
    }
}
#endif
