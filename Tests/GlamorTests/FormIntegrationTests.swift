#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// GL81, kind 3: a form mounted as an app builds one: `FormPage` holding a `FormHeader`, two `FormField`s round `TextFieldBox`es
/// (one secure) and a `ToggleCard` whose extra field appears when it is on, in a window wider than the form. Asserted from the
/// accessibility tree and the laid-out frames: names, roles, order, sizes, and what a press and a typed value do to the parts around them.
@MainActor
struct FormIntegrationTests {
    static let size = CGSize(width: 900, height: 700)

    struct NewHost: View {
        @State var name = ""
        @State var secret = ""
        @State var viaServer = false
        @State var server = ""
        var body: some View {
            FormPage {
                FormHeader(symbol: "server.rack", tint: G.accentFg, title: "New host", subtitle: "Add a server to manage")
                FormField(label: "Host name", help: "The name you call it by") {
                    TextFieldBox(placeholder: "web-1", text: $name, label: "Host name")
                }
                FormField(label: "Password") {
                    TextFieldBox(placeholder: "Password", text: $secret, secure: true, label: "Password")
                }
                ToggleCard(title: "Reach through a server", help: "Use a jump host", isOn: $viaServer) {
                    FormField(label: "Jump host") { TextFieldBox(placeholder: "jump-1", text: $server, label: "Jump host") }
                }
                Button("Fill in") { name = "web-9" }
                Text(verbatim: "typed: \(name)")
            }
        }
    }

    private func mount() async -> HostedScene<NewHost> {
        let scene = HostedScene(NewHost(), size: Self.size)
        await scene.settle()
        return scene
    }

    private func fields(_ scene: HostedScene<NewHost>) -> [HostedScene<NewHost>.Node] {
        scene.nodes().filter { $0.role == NSAccessibility.Role.textField.rawValue }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    @Test func theFieldsAreNamedAndReadDownThePageInOrderAndThePasswordFieldIsSecure() async throws {
        let scene = await mount()
        let found = fields(scene)
        #expect(found.map(\.label) == ["Host name", "Password"], "the tree:\n\(scene.dump())")
        #expect(found.map { $0.subrole == NSAccessibility.Subrole.secureTextField.rawValue } == [false, true],
                "only the password field is a secure text field: \(found.map(\.subrole))")
        let title = try #require(scene.node(named: "New host"), "the tree:\n\(scene.dump())")
        #expect(title.frame.minY < found[0].frame.minY, "the header is above the first field")
    }

    /// The column is 640 wide with its 32 sides inside, centred in the window. The tree lists the text inside each field's box (the box
    /// is 12 in on every side of it), so the box is read from it: 32 high with its text centred, 8 under its label, and `FormField`'s help 8 under the box.
    @Test func theColumnIs640WideCentredAndEachFieldIs32HighWithItsLabelAboveIt() async throws {
        let scene = await mount()
        let found = fields(scene)
        let inner = G.Width.form - 2 * G.Space.s32
        for field in found {
            let box = CGRect(x: field.frame.minX - G.Space.s12, y: field.frame.midY - G.Height.control32 / 2,
                             width: field.frame.width + 2 * G.Space.s12, height: G.Height.control32)
            #expect(abs(box.width - inner) < 0.5, "\(field.label) box \(box), text \(field.frame)")
            #expect(abs(box.midX - Self.size.width / 2) < 0.5, "centred: \(field.label) box \(box)")
            let label = try #require(scene.nodes().first { $0.name == field.label && $0.role == NSAccessibility.Role.staticText.rawValue },
                                     "the field's visible label is not in the tree:\n\(scene.dump())")
            #expect(abs(box.minY - (label.frame.maxY + G.Space.s8)) < 0.5, "the box is 8 under its label: label \(label.frame), box \(box)")
        }
        let help = try #require(scene.node(named: "The name you call it by"), "the help line is not in the tree:\n\(scene.dump())")
        #expect(abs(help.frame.minY - (found[0].frame.midY + G.Height.control32 / 2 + G.Space.s8)) < 0.5, "the help is 8 under the box: \(help.frame)")
        let top = try #require(scene.node(named: "New host"))
        #expect(top.frame.minY >= G.Space.s24 - 0.5, "the page keeps its 24 at the top: \(top.frame)")
    }

    /// State reaches the field through its binding, and the line under the form echoes it: a button in the form sets the state, the
    /// field's own value (what VoiceOver reads) follows. Typing needs a key window, which the window check proves.
    @Test func aButtonThatSetsTheStateFillsTheFieldThroughItsBinding() async throws {
        let scene = await mount()
        let before = try #require(fields(scene).first)
        #expect(before.value == "", "the field starts empty: \(before.value)")
        #expect(scene.press(try #require(scene.node(named: "Fill in", role: .button), "the tree:\n\(scene.dump())")))
        await scene.settle()
        let after = try #require(fields(scene).first)
        #expect(after.value == "web-9", "the field did not follow its binding:\n\(scene.dump())")
        #expect(scene.node(named: "typed: web-9") != nil, "the tree:\n\(scene.dump())")
    }

    /// The switch is a check box named by the card's title; turning it on adds the jump host field below it, and off removes it.
    @Test func theSwitchAddsAndRemovesItsFieldBelowIt() async throws {
        let scene = await mount()
        #expect(fields(scene).map(\.label) == ["Host name", "Password"])
        let toggle = try #require(scene.nodes().first { $0.role == NSAccessibility.Role.checkBox.rawValue && $0.label == "Reach through a server" },
                                  "the tree:\n\(scene.dump())")
        #expect(scene.press(toggle), "the switch has no press action")
        await scene.settle()
        let on = fields(scene)
        #expect(on.map(\.label) == ["Host name", "Password", "Jump host"], "the tree:\n\(scene.dump())")
        let card = try #require(scene.node(named: "Use a jump host"))
        #expect(on[2].frame.minY > card.frame.maxY - 0.5, "the extra field sits below the card's head: \(on[2].frame) \(card.frame)")
        let again = try #require(scene.nodes().first { $0.role == NSAccessibility.Role.checkBox.rawValue })
        #expect(scene.press(again))
        await scene.settle()
        #expect(fields(scene).map(\.label) == ["Host name", "Password"], "the tree:\n\(scene.dump())")
    }
}
#endif
