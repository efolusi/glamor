#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// The live switch on iOS: the system switch after the words in a row a finger can hit, growing with Dynamic Type.
extension LiveSwitchTests {
    private func size<V: View>(_ view: V, _ type: DynamicTypeSize = .large, width: CGFloat = 358) -> CGSize {
        UIHostingController(rootView: view.environment(\.dynamicTypeSize, type)).sizeThatFits(in: CGSize(width: width, height: CGFloat.infinity))
    }

    @Test func theRowIsATouchTarget() {
        #expect(LiveSwitch.minHeight == G.touch)
        #expect(size(LiveSwitch(isOn: .constant(true))).height >= 44)
    }

    @Test func theDotIsDrawnOnlyWhileLiveOnIOS() {
        let live = size(LiveSwitch("Updates", isOn: .constant(true))).width
        let paused = size(LiveSwitch("Updates", isOn: .constant(true), isPaused: true)).width
        #expect(live - paused >= 15, "the 8 dot and its 8 gap: live \(live), paused \(paused)")
    }

    @Test func thePausedLineGrowsAndWraps() {
        let line = LivePausedLine(position: TablePosition(first: 511, last: 523, total: 1000))
        let oneLine = size(Text(verbatim: "512").font(G.caption), .accessibility5).height
        #expect(oneLine > size(Text(verbatim: "512").font(G.caption)).height * 1.5, "the text grows")
        #expect(size(line, .accessibility5).height >= oneLine * 2 - 1, "the line wraps at the largest size")
    }
}
#endif
