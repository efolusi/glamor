import SwiftUI
import Testing
@testable import Glamor

/// The live switch and its paused line. The look comes from the approved first-screen design: a 6 dot before 12 point medium
/// words, 8 apart, then the switch; the dot is gone while paused, and the quiet line reads "512–524 of 1,000. Paused while you
/// scroll.". These tests run on both systems; the mounted ones below are the Mac's.
@MainActor
struct LiveSwitchTests {
    @Test func itIsLiveOnlyWhenOnAndNotPaused() {
        #expect(LiveSwitch.phase(isOn: true, isPaused: false) == .live)
        #expect(LiveSwitch.phase(isOn: true, isPaused: true) == .paused)
        #expect(LiveSwitch.phase(isOn: false, isPaused: false) == .off)
        #expect(LiveSwitch.phase(isOn: false, isPaused: true) == .off, "an off switch is not paused")
    }

    @Test func thePauseIsSpokenAfterTheVisibleWords() {
        #expect(LiveSwitch.spoken("Live updates", phase: .live, language: "en") == "Live updates")
        #expect(LiveSwitch.spoken("Live updates", phase: .off, language: "en") == "Live updates")
        #expect(LiveSwitch.spoken("Live updates", phase: .paused, language: "en") == "Live updates, Paused while you scroll")
        #expect(LiveSwitch.spoken("Pembaruan langsung", phase: .paused, language: "id") == "Pembaruan langsung, Dijeda selama Anda menggulir")
    }

    @Test func theWordsAreTheCallersOrTheLibrarys() {
        #expect(LiveSwitch("Live jobs", isOn: .constant(true)).title == "Live jobs")
        #expect(LiveSwitch(isOn: .constant(true)).title == GlamorText.string(.liveTitle))
        #expect(GlamorText.string(.liveTitle, language: "en") == "Live updates")
        #expect(GlamorText.string(.liveTitle, language: "id") == "Pembaruan langsung")
    }

    @Test func thePausedLineSaysTheRowsThenThePause() {
        let position = TablePosition(first: 511, last: 523, total: 1000)
        #expect(LivePausedLine.shown(position, language: "en") == "512\u{2013}524 of 1,000. Paused while you scroll.")
        #expect(LivePausedLine.shown(position, language: "id") == "512\u{2013}524 dari 1.000. Dijeda selama Anda menggulir.")
        #expect(LivePausedLine.spoken(position, language: "en") == "Rows 512 to 524 of 1,000. Paused while you scroll.")
        #expect(LivePausedLine.shown(nil, language: "en") == "Paused while you scroll.")
        #expect(LivePausedLine.spoken(nil, language: "id") == "Dijeda selama Anda menggulir.")
    }

    @Test func theDotIsTheOkColourAndTheGapTheLabelIconOne() {
        #expect(LiveSwitch.dotTone == G.ok)
        #expect(LiveSwitch.gap == 8)
        #expect(LivePausedLine.ink == G.text2)
        #expect(LiveSwitch.ink(enabled: true) == G.text)
        #expect(LiveSwitch.ink(enabled: false) == G.text3, "a disabled switch dims its words")
    }
}

#if os(macOS)
import AppKit

extension LiveSwitchTests {
    @Test func theMacSizesAreTheDesigns() {
        #expect(LiveSwitch.dotSide == 6)
        #expect(LiveSwitch.minHeight == 28)
    }

    /// The dot is a shape, 3:1, and the paused line is read, 4.5:1, on the panel and the window in every mode.
    @Test func theDotAndTheLineReadInEveryMode() {
        typealias C = GlamorTokens.Color
        for (dark, high) in ColorMeasure.allModes {
            for ground in [C.surfacePanel, C.surfacePage] {
                let dot = ConnectionPartsTests.ratio(C.success600, on: ground, dark: dark, high: high)
                #expect(dot >= 3, "dark=\(dark) high=\(high) ratio=\(dot)")
                let line = ConnectionPartsTests.ratio(C.textSecondary, on: ground, dark: dark, high: high)
                #expect(line >= 4.5, "dark=\(dark) high=\(high) ratio=\(line)")
            }
        }
    }

    /// The dot and its gap (6 and 8) are there only while live; paused and off are the same width.
    @Test func theDotIsDrawnOnlyWhileLive() {
        func width(on: Bool, paused: Bool) -> CGFloat {
            NSHostingView(rootView: LiveSwitch("Updates", isOn: .constant(on), isPaused: paused)).fittingSize.width
        }
        let live = width(on: true, paused: false), paused = width(on: true, paused: true)
        #expect(abs(live - paused - 14) <= 1, "live \(live), paused \(paused)")
        #expect(abs(width(on: false, paused: true) - paused) <= 1)
    }

    /// The track is the library's 32 (the card size), read from the laid-out width: what is left of it without the words and the gap.
    @Test func theTrackIsTheCardSize() {
        let whole = NSHostingView(rootView: LiveSwitch("Updates", isOn: .constant(false))).fittingSize.width
        let words = NSHostingView(rootView: Text(verbatim: "Updates").textStyle(.caption.weight(.medium))).fittingSize.width
        #expect(abs(whole - words - 8 - 32) <= 1.5, "whole \(whole), words \(words)")
    }

    struct Host: View {
        @State var on = true
        var paused = false
        var body: some View {
            VStack {
                LiveSwitch("Updates", isOn: $on, isPaused: paused)
                Text(verbatim: on ? "state: on" : "state: off")
            }
        }
    }

    /// One switch with its name and value; the words beside it belong to it and a press flips it.
    @Test func voiceOverReadsOneSwitchAndAPressTurnsItOff() async throws {
        let scene = HostedScene(Host(), size: CGSize(width: 320, height: 160))
        await scene.settle()
        let toggle = try #require(scene.node(named: "Updates", role: .checkBox), "the tree:\n\(scene.dump())")
        #expect(toggle.value == "1", "the tree:\n\(scene.dump())")
        #expect(toggle.frame.height >= 28 - 0.5, "\(toggle.frame)")
        #expect(toggle.frame.width > 32 + 8 + 14, "the words are part of the target: \(toggle.frame)")
        #expect(scene.node(named: "Updates", role: .staticText) == nil, "the words are not read apart:\n\(scene.dump())")
        #expect(scene.press(toggle))
        await scene.settle()
        #expect(scene.node(named: "state: off") != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "Updates", role: .checkBox)?.value == "0", "the tree:\n\(scene.dump())")
    }

    @Test func aPausedSwitchStaysOnAndSaysWhy() async throws {
        let scene = HostedScene(Host(paused: true), size: CGSize(width: 320, height: 160))
        await scene.settle()
        let toggle = try #require(scene.node(named: LiveSwitch.spoken("Updates", phase: .paused), role: .checkBox), "the tree:\n\(scene.dump())")
        #expect(toggle.value == "1", "the tree:\n\(scene.dump())")
    }

    @Test func thePausedLineIsOneElement() async {
        let position = TablePosition(first: 511, last: 523, total: 1000)
        let scene = HostedScene(LivePausedLine(position: position), size: CGSize(width: 320, height: 40))
        await scene.settle()
        #expect(scene.nodes().filter { $0.name == LivePausedLine.spoken(position) }.count == 1, "the tree:\n\(scene.dump())")
    }
}
#endif
