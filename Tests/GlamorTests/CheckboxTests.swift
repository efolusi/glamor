#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The Checkbox (komando's Checkbox card): a 16 box of radius 4, 8 before its label, in a row at least 24 high. Off it is `field`
/// with the control edge; under the pointer the panel's hover; on it is the copper edge with a check, so on is never told by colour
/// alone. VoiceOver reads the system checkbox, and a press flips it.
struct CheckboxTests {
    @Test func theBoxIs16WithRadius4And8BeforeItsLabel() {
        #expect(CheckboxLook.box == 16)
        #expect(CheckboxLook.radius == G.Radius.r4)
        #expect(CheckboxLook.gap == G.Space.s8)
        #expect(CheckboxLook.hitArea == G.Height.control24)
    }

    @Test func theFocusRingStaysInsideTheRow() {
        #expect(CheckboxLook.ringOuter <= CheckboxLook.hitArea)
    }

    @Test func anOffBoxIsTheFieldWithItsEdgeAndNoCheck() {
        let look = CheckboxLook(on: false, hover: false, enabled: true)
        #expect(look.fill == .field)
        #expect(look.showsEdge)
        #expect(!look.showsMark)
    }

    @Test func anOffBoxUnderThePointerTakesTheHoverFill() {
        #expect(CheckboxLook(on: false, hover: true, enabled: true).fill == .hover)
    }

    @Test func anOnBoxIsCopperWithACheckAndHoverDoesNotChangeIt() {
        for hover in [false, true] {
            let look = CheckboxLook(on: true, hover: hover, enabled: true)
            #expect(look.fill == .accent)
            #expect(look.showsMark)
            #expect(!look.showsEdge)
        }
    }

    @Test func aDisabledBoxIgnoresThePointerAndFades() {
        let look = CheckboxLook(on: false, hover: true, enabled: false)
        #expect(look.fill == .field)
        #expect(look.opacity == G.Opacity.disabled)
        #expect(CheckboxLook(on: true, hover: false, enabled: true).opacity == 1)
    }

    @MainActor @Test func theCheckReadsOnTheCopperBoxInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            #expect(ColorMeasure.ratio(CheckboxLook.mark, G.accentEdge, dark: dark, high: high) >= 3, "dark=\(dark) high=\(high)")
        }
    }

    struct Host: View {
        @State var on = false
        var body: some View {
            VStack {
                Checkbox("Remember this device", isOn: $on)
                Text(verbatim: on ? "state: on" : "state: off")
            }
        }
    }

    @MainActor
    @Test func voiceOverReadsANamedCheckboxAndAPressFlipsIt() async throws {
        let scene = HostedScene(Host(), size: CGSize(width: 320, height: 160))
        await scene.settle()
        let box = try #require(scene.nodes().first { $0.label == "Remember this device" && $0.role == NSAccessibility.Role.checkBox.rawValue },
                               "the tree:\n\(scene.dump())")
        #expect(box.value == "0")
        #expect(scene.press(box))
        await scene.settle()
        #expect(scene.node(named: "state: on") != nil, "the tree:\n\(scene.dump())")
    }
}
#endif
