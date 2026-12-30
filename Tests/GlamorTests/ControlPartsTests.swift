#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The small Mac controls, mounted and read as VoiceOver reads them: names, the chosen one, the size of the target and what a press
/// does. The focus ring of the button looks is in `FocusRingDrawsTests`, the form's fields are in `FormIntegrationTests`.
@MainActor
struct ControlPartsTests {
    private func mount<V: View>(_ view: V, _ size: CGSize = CGSize(width: 400, height: 120)) async -> HostedScene<V> {
        let scene = HostedScene(view, size: size)
        await scene.settle()
        return scene
    }

    private final class Count { var presses = 0 }

    // MARK: Choices

    private struct Chips: View {
        @State var selection: String?
        var prefix = ""
        var body: some View { ChipRow(chips: ["prod", "staging"], selection: $selection, prefix: prefix) }
    }

    @Test func aChipRowChoosesOneAndASecondPressGoesBackToAll() async throws {
        let scene = await mount(Chips())
        let all = GlamorText.string(.chipAll)
        func chosen() -> [String] { scene.buttons().filter(\.isSelected).map(\.name) }
        #expect(scene.buttons().map(\.name) == [all, "prod", "staging"], "the tree:\n\(scene.dump())")
        #expect(chosen() == [all], "nothing chosen is All")
        #expect(scene.press(try #require(scene.node(named: "prod", role: .button))))
        await scene.settle()
        #expect(chosen() == ["prod"], "the tree:\n\(scene.dump())")
        #expect(scene.press(try #require(scene.node(named: "prod", role: .button))))
        await scene.settle()
        #expect(chosen() == [all], "the tree:\n\(scene.dump())")
    }

    @Test func aChipIs28HighAndCarriesTheRowsPrefix() async throws {
        let scene = await mount(Chips(prefix: "env: "))
        let chip = try #require(scene.node(named: "env: prod", role: .button), "the tree:\n\(scene.dump())")
        #expect(abs(chip.frame.height - 28) < 0.5, "\(chip.frame)")
    }

    private struct Tabs: View {
        @State var selection = 1
        var body: some View { UnderlineTabs(items: [(1, "SSH Agent"), (2, "Saved Key"), (3, "Password")], selection: $selection) }
    }

    @Test func aPressMovesTheUnderlineAndNoTabChangesItsWidth() async throws {
        let scene = await mount(Tabs())
        func chosen() -> [String] { scene.buttons().filter(\.isSelected).map(\.name) }
        let before = scene.buttons()
        #expect(before.map(\.name) == ["SSH Agent", "Saved Key", "Password"], "the tree:\n\(scene.dump())")
        #expect(before.allSatisfy { abs($0.frame.height - 28) < 0.5 }, "\(before.map(\.frame))")
        #expect(chosen() == ["SSH Agent"])
        #expect(scene.press(before[2]))
        await scene.settle()
        #expect(chosen() == ["Password"], "the tree:\n\(scene.dump())")
        #expect(scene.buttons().map(\.frame.width) == before.map(\.frame.width), "choosing never moves a neighbour")
    }

    @Test func aTwoLineRowIs52HighAndSaysItIsSelected() async throws {
        let scene = await mount(Button {} label: { Text(verbatim: "web-1") }.rowButton(selected: true, height: G.Row.twoLine))
        let row = try #require(scene.node(named: "web-1", role: .button), "the tree:\n\(scene.dump())")
        #expect(row.isSelected, "the tree:\n\(scene.dump())")
        #expect(abs(row.frame.height - 52) < 0.5, "\(row.frame)")
    }

    // MARK: Buttons

    @Test func aLinkButtonIsNamedByItsWordsAloneAndRunsItsAction() async throws {
        let count = Count()
        let scene = await mount(LinkButton(title: "View all 4") { count.presses += 1 })
        #expect(scene.buttons().map(\.name) == ["View all 4"], "the chevron is not read:\n\(scene.dump())")
        #expect(scene.press(try #require(scene.buttons().first)))
        #expect(count.presses == 1)
    }

    @Test func aHoverCardIsOneButtonAroundItsContent() async throws {
        let count = Count()
        let scene = await mount(HoverCard(action: { count.presses += 1 }) { Text(verbatim: "web-1") })
        let card = try #require(scene.node(named: "web-1", role: .button), "the tree:\n\(scene.dump())")
        #expect(scene.buttons().count == 1)
        #expect(abs(card.frame.width - 400) < 0.5, "the whole card is the target: \(card.frame)")
        #expect(scene.press(card))
        #expect(count.presses == 1)
    }

    /// The text goes to the pasteboard without the characters a terminal acts on; line breaks and tabs stay. What the person had
    /// on the pasteboard is put back.
    @Test func aCopyButtonCopiesTheTextWithoutControlCharacters() async throws {
        let board = NSPasteboard.general
        let before = (board.pasteboardItems ?? []).map { item -> NSPasteboardItem in
            let copy = NSPasteboardItem()
            for type in item.types { if let data = item.data(forType: type) { copy.setData(data, forType: type) } }
            return copy
        }
        defer {
            board.clearContents()
            if !before.isEmpty { board.writeObjects(before) }
        }
        let scene = await mount(CopyButton(text: "ls\u{1B}[0m\t-l\nexit\u{7F}\n", help: "Copy the command"))
        let button = try #require(scene.node(named: "Copy the command", role: .button), "the tree:\n\(scene.dump())")
        #expect(abs(button.frame.width - 24) < 0.5 && abs(button.frame.height - 24) < 0.5, "\(button.frame)")
        #expect(scene.press(button))
        #expect(board.string(forType: .string) == "ls[0m\t-l\nexit\n")
    }

    @Test func aCopyButtonWithNoHelpIsNamedCopy() {
        #expect(CopyButton(text: "x").help == GlamorText.string(.copy))
    }

    // MARK: Clearing a field

    private struct Filter: View {
        @State var text = "web"
        var body: some View { FilterField(placeholder: "Filter hosts", text: $text) }
    }

    private struct Search: View {
        @State var text = "web"
        var body: some View { SearchBar(placeholder: "Find a host", text: $text) }
    }

    /// The target is 24 pt (WCAG 2.5.8) and centred on the 12 glyph, which stays 8 in from the field's edge.
    @Test func theFilterFieldsClearButtonIsA24PointTargetAroundAGlyphThatStays() async throws {
        let scene = await mount(Filter(), CGSize(width: 240, height: 60))
        let clear = try #require(scene.node(named: GlamorText.string(.clearFilter), role: .button), "the tree:\n\(scene.dump())")
        #expect(clear.frame.width >= 24 && clear.frame.height >= 24, "\(clear.frame)")
        #expect(abs(clear.frame.midX - (240 - 8 - 6)) < 1, "\(clear.frame)")
        #expect(scene.press(clear))
        await scene.settle()
        #expect(scene.node(named: GlamorText.string(.clearFilter)) == nil, "an empty field has nothing to clear:\n\(scene.dump())")
    }

    @Test func theSearchBarsClearButtonIsAtLeast24PointsAndEmptiesTheField() async throws {
        let scene = await mount(Search(), CGSize(width: 300, height: 60))
        let clear = try #require(scene.node(named: GlamorText.string(.clearSearch), role: .button), "the tree:\n\(scene.dump())")
        #expect(clear.frame.width >= 24 && clear.frame.height >= 24, "\(clear.frame)")
        #expect(scene.press(clear))
        await scene.settle()
        #expect(scene.node(named: GlamorText.string(.clearSearch)) == nil, "the tree:\n\(scene.dump())")
    }

    // MARK: Hover and pressed

    private struct Ground: View {
        @Environment(\.hoverGround) private var ground
        var body: some View { Text(verbatim: "\(ground)") }
    }

    @Test func aCardTellsItsItemsTheySitOnACard() async {
        let scene = await mount(VStack { Ground(); Ground().card(); Ground().hoverGround(.window) })
        let names = scene.nodes().map(\.name).filter { !$0.isEmpty }
        #expect(names == ["panel", "card", "window"], "the tree:\n\(scene.dump())")
    }

    @Test func eachGroundHasItsHoverFillAndPressedWins() {
        #expect(G.Hover.fill(on: .card) == G.Hover.onCard)
        #expect(G.Hover.fill(on: .panel) == G.Hover.onPanel)
        #expect(G.Hover.fill(on: .window) == G.Hover.onWindow)
        #expect(G.Hover.item(hover: true, pressed: true, on: .card) == G.Hover.pressed)
        #expect(G.Hover.item(hover: false, pressed: true, on: .card) == G.Hover.pressed)
        #expect(G.Hover.item(hover: true, pressed: false, on: .window) == G.Hover.onWindow)
        #expect(G.Hover.item(hover: false, pressed: false, on: .card) == .clear)
    }

    @Test func aPressedReaderFollowsTheButtonAroundIt() async {
        let reader = PressedReader { Text(verbatim: $0 ? "pressed" : "rest") }
        let scene = await mount(VStack { reader; reader.environment(\.buttonPressed, true) })
        #expect(scene.nodes().map(\.name).filter { !$0.isEmpty } == ["rest", "pressed"], "the tree:\n\(scene.dump())")
    }
}
#endif
