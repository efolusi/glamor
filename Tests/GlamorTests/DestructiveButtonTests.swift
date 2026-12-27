#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The destructive button, beside primary, secondary and ghost: a danger fill with its own ink ("Deny waiver"). 32 high, 28 compact,
/// darker under the pointer and faded when disabled, as the primary is.
struct DestructiveButtonTests {
    @Test func theFillFollowsTheState() {
        #expect(DestructiveButtonStyle.fill(enabled: true, hover: false, pressed: false) == .rest)
        #expect(DestructiveButtonStyle.fill(enabled: true, hover: true, pressed: false) == .hover)
        #expect(DestructiveButtonStyle.fill(enabled: true, hover: false, pressed: true) == .hover)
        #expect(DestructiveButtonStyle.fill(enabled: false, hover: true, pressed: true) == .disabled)
    }

    @Test func theLabelReadsOnTheFillInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            #expect(ColorMeasure.ratio(G.onDanger, G.danger, dark: dark, high: high) >= 4.5, "rest dark=\(dark) high=\(high)")
            #expect(ColorMeasure.ratio(G.onDanger, G.dangerHover, dark: dark, high: high) >= 4.5, "hover dark=\(dark) high=\(high)")
        }
    }

    @Test func theFillStandsOutFromTheCardInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            #expect(ColorMeasure.ratio(G.danger, G.card, dark: dark, high: high) >= 3, "dark=\(dark) high=\(high)")
        }
    }

    struct Host: View {
        @State var denied = false
        var body: some View {
            VStack {
                Button("Deny waiver") { denied = true }.destructiveButton()
                Button("Deny") {}.destructiveButton(compact: true)
                Text(verbatim: denied ? "denied" : "open")
            }
        }
    }

    @MainActor
    @Test func theButtonIsNamedByItsWordsIs32HighAndAPressRunsIt() async throws {
        let scene = HostedScene(Host(), size: CGSize(width: 320, height: 200))
        await scene.settle()
        let button = try #require(scene.node(named: "Deny waiver", role: .button), "the tree:\n\(scene.dump())")
        #expect(abs(button.frame.height - G.Height.control32) < 0.5, "\(button.frame)")
        let compact = try #require(scene.node(named: "Deny", role: .button), "the tree:\n\(scene.dump())")
        #expect(abs(compact.frame.height - G.Height.control28) < 0.5, "\(compact.frame)")
        #expect(scene.press(button))
        await scene.settle()
        #expect(scene.node(named: "denied") != nil, "the tree:\n\(scene.dump())")
    }
}
#endif
