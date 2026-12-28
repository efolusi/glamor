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

    @Test func thePointerFindsA28HighLine() {
        #expect(SwitchMetric.hitHeight == G.Height.control28)
    }

    @Test func theHoverMixIsTheCardsAndLighterOnTheOnTrack() {
        #expect(SwitchMetric.hoverMix(on: false) == 0.15)
        #expect(SwitchMetric.hoverMix(on: true) == 0.12)
    }

    /// The on track is the copper edge, 3:1 or more on a card in every mode, so on is seen as on (WCAG 1.4.11);
    /// the off track is the control edge, 3:1 too.
    @MainActor @Test func bothTracksStandOutFromTheCardInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            #expect(ColorMeasure.ratio(G.accentEdge, G.card, dark: dark, high: high) >= 3, "on dark=\(dark) high=\(high)")
            #expect(ColorMeasure.ratio(G.controlEdge, G.card, dark: dark, high: high) >= 3, "off dark=\(dark) high=\(high)")
        }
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
