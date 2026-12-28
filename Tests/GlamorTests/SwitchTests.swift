#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The bare Switch (ToggleCard is the card with one inside): komando's Switch card, a 28 by 16 track with a 12 thumb 2 in from
/// its edge, a 28 high line to hit. VoiceOver reads the system toggle it stands for: its name, on or off, and a press flips it.
struct SwitchTests {
    @Test func theTrackIs28By16WithA12Thumb() {
        #expect(SwitchMetric.trackWidth == 28)
        #expect(SwitchMetric.trackHeight == 16)
        #expect(SwitchMetric.thumb == 12)
        #expect(SwitchMetric.inset == G.Space.s2)
    }

    @Test func theThumbSits2InOffAnd14InOn() {
        #expect(SwitchMetric.thumbOffset(on: false) == 2)
        #expect(SwitchMetric.thumbOffset(on: true) == 14)
    }

    /// ToggleCard's switch keeps the approved 32 by 18 track of the system small switch, with a 14 thumb 2 in.
    @Test func theCardSizeIs32By18WithA14Thumb() {
        #expect(SwitchMetric.track(.card) == CGSize(width: 32, height: 18))
        #expect(SwitchMetric.thumb(.card) == 14)
        #expect(SwitchMetric.thumbOffset(on: false, size: .card) == 2)
        #expect(SwitchMetric.thumbOffset(on: true, size: .card) == 16)
        #expect(SwitchMetric.track(.regular) == CGSize(width: 28, height: 16))
    }

    @Test func thePointerFindsA28HighLine() {
        #expect(SwitchMetric.hitHeight == G.Height.control28)
    }

    @Test func theHoverMixIsTheCardsAndLighterOnTheOnTrack() {
        #expect(SwitchMetric.hoverMix(on: false) == 0.15)
        #expect(SwitchMetric.hoverMix(on: true) == 0.12)
    }

    /// GL156: in copper and the olive sample, in all four modes, each track stands 3:1 or more off the card (the off track by
    /// its outline, WCAG 1.4.11), and in dark and dark Increase contrast on stands 2:1 or more off the inside of the off track.
    @Test(arguments: AccentThemeTests.allModes) func theTracksStandOffTheCardAndApartInDark(dark: Bool, high: Bool) {
        for (name, theme) in AccentThemeTests.themes {
            let on = SwitchLook.onTrack(theme)
            #expect(Self.ratio(on, GlamorTokens.Color.surfaceCard, dark, high) >= 3, "\(name) on/card dark=\(dark) high=\(high)")
            #expect(Self.ratio(SwitchLook.offEdge, GlamorTokens.Color.surfaceCard, dark, high) >= 3, "\(name) off/card dark=\(dark) high=\(high)")
            if dark {
                #expect(Self.ratio(on, SwitchLook.offFill, dark, high) >= 2, "\(name) on/off dark=\(dark) high=\(high)")
            }
        }
    }

    /// In dark the on track is the primary button's fill; in light it is the accent edge (the fill is under 3:1 on a light card).
    @Test func theOnTrackIsTheFillInDarkAndTheEdgeInLight() {
        for (_, theme) in AccentThemeTests.themes {
            let on = SwitchLook.onTrack(theme), f = theme.family
            #expect(on.dark == f.fill.dark && on.increasedDark == f.fill.increasedDark)
            #expect(on.light == f.edge.light && on.increasedLight == f.edge.increasedLight)
        }
    }

    static func ratio(_ a: GlamorTokens.ColorPair, _ b: GlamorTokens.ColorPair, _ dark: Bool, _ high: Bool) -> Double {
        func pick(_ p: GlamorTokens.ColorPair) -> GlamorTokens.RGBA { dark ? (high ? p.increasedDark : p.dark) : (high ? p.increasedLight : p.light) }
        return AccentTheme.contrast(pick(a), pick(b))
    }

    struct Host: View {
        @State var on = false
        var body: some View {
            VStack {
                Switch(title: "Open at login", isOn: $on)
                Text(verbatim: on ? "state: on" : "state: off")
            }
        }
    }

    @MainActor
    @Test func voiceOverReadsANamedToggleAndAPressFlipsIt() async throws {
        let scene = HostedScene(Host(), size: CGSize(width: 320, height: 160))
        await scene.settle()
        let toggle = try #require(scene.nodes().first { $0.label == "Open at login" && $0.role == NSAccessibility.Role.checkBox.rawValue },
                                  "the tree:\n\(scene.dump())")
        #expect(toggle.value == "0")
        #expect(scene.press(toggle))
        await scene.settle()
        #expect(scene.node(named: "state: on") != nil, "the tree:\n\(scene.dump())")
    }

    /// ToggleCard's switch reads as the system switch did: AXCheckBox, subrole AXToggle, its name, value 1 when on.
    @MainActor
    @Test func theToggleCardSwitchIsAnAXToggleWithItsName() async throws {
        let card = ToggleCard(title: "Send reports", help: "Reports arrive each morning.", isOn: .constant(true)) { EmptyView() }
        let scene = HostedScene(card.frame(width: 320), size: CGSize(width: 360, height: 160))
        await scene.settle()
        let toggle = try #require(scene.nodes().first { $0.label == "Send reports" && $0.role == NSAccessibility.Role.checkBox.rawValue },
                                  "the tree:\n\(scene.dump())")
        #expect(toggle.subrole == NSAccessibility.Subrole.toggle.rawValue, "the tree:\n\(scene.dump())")
        #expect(toggle.value == "1")
        #expect(abs(toggle.frame.width - 32) < 0.5, "\(toggle.frame)")
        // The help line is the hint (AXHelp), as the window check reads it.
        let sel = NSSelectorFromString("accessibilityHelp")
        let help = toggle.element.responds(to: sel) ? toggle.element.perform(sel)?.takeUnretainedValue() as? String : nil
        #expect(help == "Reports arrive each morning.", "help \(String(describing: help))")
    }

    @MainActor
    @Test func theSwitchTakesA28HighLineAndIs28Wide() async throws {
        let scene = HostedScene(Host(), size: CGSize(width: 320, height: 160))
        await scene.settle()
        let toggle = try #require(scene.nodes().first { $0.label == "Open at login" }, "the tree:\n\(scene.dump())")
        #expect(abs(toggle.frame.height - G.Height.control28) < 0.5, "\(toggle.frame)")
        #expect(abs(toggle.frame.width - SwitchMetric.trackWidth) < 0.5, "\(toggle.frame)")
    }
}
#endif
