import SwiftUI

/// The live switch: turns a list's live updates on and off, with a dot before its words while new rows stream in.
///
/// - Live (on, not paused): the dot, the words, the switch on. Paused (on, and the person scrolled away from the newest row): no
///   dot, and the switch stays on, since it goes on by itself once they are back. Off: no dot, the switch off. The caller says when
///   it is paused, and shows `LivePausedLine` in the section's quiet line, so the pause is told in words.
/// - The dot stands still in every setting: a live list is a status, not a loading wait. It comes and goes at once, no motion.
/// - Mac: the words, the dot and the switch (32 by 18) are one button, at least 28 high, one Tab stop; Space flips it. iOS: the
///   system switch after the words, in a row at least 44 high.
/// - VoiceOver reads one switch, "Live updates", on or off; while paused its name is "Live updates, Paused while you scroll".
public struct LiveSwitch: View {
    /// The words beside the switch, and its VoiceOver name.
    public let title: String
    @Binding public var isOn: Bool
    /// True while the updates wait because the person scrolled away from the newest row. It says nothing while the switch is off.
    public let isPaused: Bool

    enum Phase: CaseIterable {
        case off, live, paused
    }

    /// Dot to words, and words to switch.
    public static let gap = G.Space.labelIcon
    static let dotTone = G.ok
    /// The words' colour: `text3` while the switch is disabled, on both platforms.
    static func ink(enabled: Bool) -> Color { enabled ? G.text : G.text3 }
    #if os(macOS)
    /// The dot's side: the small dot, inside 12 point text.
    public static let dotSide = G.Dot.d6
    /// The least height the pointer finds.
    public static let minHeight = G.Height.control28
    #else
    /// The dot's side at the default text size; it grows with Dynamic Type.
    public static let dotSide = G.Dot.d8
    /// The row's least height.
    public static let minHeight = G.touch
    @Environment(\.isEnabled) private var enabled
    #endif

    /// `title`: the caller's words; nil says "Live updates" in the person's language.
    public init(_ title: String? = nil, isOn: Binding<Bool>, isPaused: Bool = false) {
        self.title = title ?? GlamorText.string(.liveTitle)
        self._isOn = isOn
        self.isPaused = isPaused
    }

    static func phase(isOn: Bool, isPaused: Bool) -> Phase {
        guard isOn else { return .off }
        return isPaused ? .paused : .live
    }

    /// The switch's VoiceOver name: the words, and why nothing arrives while it is paused. On and off are the switch's own value.
    static func spoken(_ title: String, phase: Phase, language: String? = nil) -> String {
        phase == .paused ? title + ", " + GlamorText.string(.livePaused, language: language) : title
    }

    private var phase: Phase { Self.phase(isOn: isOn, isPaused: isPaused) }

    #if os(macOS)
    public var body: some View {
        Button { isOn.toggle() } label: { Color.clear }
            .buttonStyle(LiveSwitchStyle(title: title, phase: phase))
            .focusFed()
            .accessibilityRepresentation { Toggle(Self.spoken(title, phase: phase), isOn: $isOn) }
    }
    #else
    public var body: some View {
        HStack(spacing: Self.gap) {
            if phase == .live { StatusDot(color: Self.dotTone).accessibilityHidden(true) }
            // The switch says these words, so VoiceOver does not read them twice.
            Text(title).font(G.small.weight(.medium)).foregroundStyle(Self.ink(enabled: enabled))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            Switch(title: Self.spoken(title, phase: phase), isOn: $isOn)
        }
        .frame(minHeight: Self.minHeight)
    }
    #endif
}

#if os(macOS)
/// The look of a LiveSwitch, as a button style so the focus ring (round the track) and the disabled state come from the Button.
private struct LiveSwitchStyle: ButtonStyle {
    let title: String
    let phase: LiveSwitch.Phase
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: LiveSwitch.gap) {
            if phase == .live { StatusDot(color: LiveSwitch.dotTone, size: LiveSwitch.dotSide) }
            Text(title).textStyle(.caption.weight(.medium)).foregroundStyle(LiveSwitch.ink(enabled: enabled))
                .fixedSize(horizontal: false, vertical: true)
            SwitchTrack(isOn: phase != .off, size: .card, hover: hover)
                .opacity(enabled ? 1 : G.Opacity.disabled)
        }
        .frame(minHeight: LiveSwitch.minHeight)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
    }
}
#endif

/// The words of a paused `LiveSwitch`, for the quiet line under a section's title: "512–524 of 1,000. Paused while you scroll.",
/// or "Paused while you scroll." for a list with no position. Show it in place of the section's own line, or of `TableReadout`,
/// while the updates wait; it appears at once, with no motion.
///
/// - `caption` in `text2` with even digits; it wraps and is never cut.
/// - One VoiceOver element: "Rows 512 to 524 of 1,000. Paused while you scroll."
public struct LivePausedLine: View {
    /// Where the list is scrolled to; nil says only that it is paused.
    public let position: TablePosition?

    static let ink = G.text2

    public init(position: TablePosition? = nil) {
        self.position = position
    }

    /// The line as drawn.
    static func shown(_ position: TablePosition?, language: String? = nil) -> String {
        line(position?.text(language: language), language)
    }

    /// The line as VoiceOver reads it.
    static func spoken(_ position: TablePosition?, language: String? = nil) -> String {
        line(position?.spoken(language: language), language)
    }

    private static func line(_ rows: String?, _ language: String?) -> String {
        [rows, GlamorText.string(.livePaused, language: language)].compactMap { $0 }.map { $0 + "." }.joined(separator: " ")
    }

    public var body: some View {
        Text(verbatim: Self.shown(position))
            #if os(macOS)
            .textStyle(.caption)
            #else
            .font(G.caption)
            #endif
            .monospacedDigit()
            .foregroundStyle(Self.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Self.spoken(position))
            .accessibilityAddTraits(position == nil ? [] : .updatesFrequently)
    }
}
