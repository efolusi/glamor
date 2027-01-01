import SwiftUI
import Testing
@testable import Glamor

/// The check list. The look comes from the approved first-screen design: a 16 icon, rows 10 apart, the check's own name in mono
/// on a chip, and for a check that needs attention a plain line and "Details for support". These tests run on both systems; the
/// mounted ones below are the Mac's.
@MainActor
struct CheckListTests {
    /// Also the rows of the review pictures.
    static let items = [
        CheckItem(name: "Service answers", status: .passed, key: "daemon"),
        CheckItem(name: "Rules file", status: .passed, key: "rules file"),
        CheckItem(name: "Website names checked", status: .passed, key: "name lookups"),
        CheckItem(name: "Sensor", status: .needsAttention, key: "sensor: 16", detail: "2 of 16 sensor checks need attention."),
        CheckItem(name: "Sensor may start", status: .needsAttention, key: "sensor: permission",
                  detail: "The service is not allowed to start its sensor.",
                  support: "The sensor was refused: operation not permitted. Give the service the capability it lacks, then restart it."),
        CheckItem(name: "Connections checked in time", status: .needsAttention, key: "sensor: queue",
                  detail: "New connections pass without a check."),
    ]

    @Test func theStatusIsToldByShapeAndWordNotOnlyColour() {
        #expect(CheckList.symbol(.passed) == "checkmark.circle")
        #expect(CheckList.symbol(.needsAttention) == "exclamationmark.circle")
        #expect(CheckList.tone(.passed) == G.ok)
        #expect(CheckList.tone(.needsAttention) == G.danger)
        #expect(CheckList.spokenValue(.passed, language: "en") == "Passed")
        #expect(CheckList.spokenValue(.needsAttention, language: "en") == "Needs attention")
        #expect(CheckList.spokenValue(.passed, language: "id") == "Lulus")
        #expect(CheckList.spokenValue(.needsAttention, language: "id") == "Perlu diperhatikan")
    }

    @Test func aRowSaysItsNameItsKeyThenWhatIsWrong() {
        #expect(CheckList.spoken(Self.items[0]) == "Service answers, daemon")
        #expect(CheckList.spoken(Self.items[3]) == "Sensor, sensor: 16. 2 of 16 sensor checks need attention.")
        #expect(CheckList.spoken(CheckItem(name: "Rules file", status: .passed)) == "Rules file")
    }

    @Test func theDisclosureIsNamedByItsCheck() {
        #expect(CheckList.disclosureName(Self.items[4], language: "en") == "Details for support: Sensor may start")
        #expect(CheckList.disclosureName(Self.items[4], language: "id") == "Detail untuk dukungan: Sensor may start")
        #expect(CheckList.chevron(isOpen: false) == "chevron.right")
        #expect(CheckList.chevron(isOpen: true) == "chevron.down")
    }

    @Test func anEmptyTextIsNoText() {
        let item = CheckItem(name: "Rules file", status: .passed, key: "", detail: "", support: "")
        #expect(item.key == nil && item.detail == nil && item.support == nil)
        #expect(item.id == "Rules file")
    }

    @Test func theIdIsTheCallersThenTheKeyThenTheName() {
        #expect(CheckItem(name: "Rules file", status: .passed, key: "rules", id: "a").id == "a")
        #expect(CheckItem(name: "Rules file", status: .passed, key: "rules").id == "rules")
        #expect(CheckItem(name: "Rules file", status: .passed).id == "Rules file")
    }

    @Test func theSizesAreTheDesigns() {
        #expect(CheckList.rowGap == 10)
        #expect(CheckList.iconSide == 16)
        #expect(CheckList.iconGap == 10)
        #expect(CheckList.lineGap == 4)
    }

    /// A command's text shows, speaks and copies no escape code and no direction override; its line breaks stay in the message.
    @Test func aCommandsTextIsCleaned() {
        let item = CheckItem(name: "Rules\u{1B}[31m file\n", status: .needsAttention, key: "rules\u{202E} file",
                             detail: "\u{1B}[1mRefused\u{1B}[0m", support: "\u{1B}[31mrefused\u{1B}[0m\nrun \u{202E}fix\u{202C} now")
        #expect(item.name == "Rules file")
        #expect(item.key == "rules file")
        #expect(item.detail == "Refused")
        #expect(item.support == "refused\nrun fix now")
        #expect(item.id == "rules file")
        #expect(CheckList.spoken(item) == "Rules file, rules file. Refused")
        let bare = CheckItem(name: "Rules file", status: .passed, key: "\u{202E}", support: "\u{1B}[0m")
        #expect(bare.key == nil && bare.support == nil, "a text of hidden characters alone is no text")
    }
}

#if os(macOS)
import AppKit

extension CheckListTests {
    /// The icons are shapes, 3:1 on the panel and a card; the words are read, 4.5:1, the chip's and the message's on the sunken ground.
    @Test func theListReadsInEveryMode() {
        typealias C = GlamorTokens.Color
        for (dark, high) in ColorMeasure.allModes {
            for ground in [C.surfacePanel, C.surfaceCard] {
                for tone in [C.success600, C.danger600] {
                    let value = ConnectionPartsTests.ratio(tone, on: ground, dark: dark, high: high)
                    #expect(value >= 3, "dark=\(dark) high=\(high) ratio=\(value)")
                }
                let line = ConnectionPartsTests.ratio(C.textSecondary, on: ground, dark: dark, high: high)
                #expect(line >= 4.5, "dark=\(dark) high=\(high) ratio=\(line)")
            }
            for ink in [C.textMuted, C.textSecondary] {
                let value = ConnectionPartsTests.ratio(ink, on: C.surfaceSunken, dark: dark, high: high)
                #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
            }
        }
    }

    @Test func voiceOverReadsOneElementPerCheckWithItsStatus() async throws {
        let scene = HostedScene(CheckList(Self.items).frame(width: 300), size: CGSize(width: 340, height: 480))
        await scene.settle()
        for item in Self.items {
            let found = scene.nodes().filter { $0.name == CheckList.spoken(item) }
            #expect(found.count == 1, "\(item.name), the tree:\n\(scene.dump())")
            #expect(found.first?.value == CheckList.spokenValue(item.status), "\(item.name), the tree:\n\(scene.dump())")
        }
        #expect(scene.node(named: "daemon") == nil, "the chip is not read apart:\n\(scene.dump())")
        #expect(scene.buttons().count == 1, "only a check with a message has a button:\n\(scene.dump())")
    }

    @Test func theMessageOpensAndClosesInPlace() async throws {
        let item = Self.items[4], message = try #require(item.support), name = CheckList.disclosureName(item)
        let scene = HostedScene(CheckList([item]).frame(width: 300), size: CGSize(width: 340, height: 240))
        await scene.settle()
        #expect(scene.node(named: message) == nil, "the message starts closed:\n\(scene.dump())")
        let closed = try #require(scene.node(named: name, role: .button), "the tree:\n\(scene.dump())")
        #expect(closed.value == GlamorText.string(.sidebarCollapsed), "the tree:\n\(scene.dump())")
        #expect(closed.frame.height >= 24 - 0.5, "\(closed.frame)")
        #expect(scene.press(closed))
        await scene.settle()
        #expect(scene.node(named: message) != nil, "the tree:\n\(scene.dump())")
        let opened = try #require(scene.node(named: name, role: .button), "the tree:\n\(scene.dump())")
        #expect(opened.value == GlamorText.string(.sidebarExpanded), "the tree:\n\(scene.dump())")
        #expect(scene.press(opened))
        await scene.settle()
        #expect(scene.node(named: message) == nil, "a second press closes it:\n\(scene.dump())")
    }

    /// The whole message goes to the pasteboard. The pasteboard is the test's own, since reading the general one can ask the person.
    @Test func theMessageIsCopiedWhole() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let message = try #require(Self.items[4].support)
        SupportText.copy(message, to: board)
        #expect(board.string(forType: .string) == message)
    }

    /// VoiceOver's action and ⌘C are on the message. That Tab reaches it and draws its ring is `FocusRingDrawsTests`' (`checkMessage`).
    @Test func theMessageHasACopyActionAndACopyCommand() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: root.appendingPathComponent("Sources/Glamor/Text/CheckList.swift"), encoding: .utf8)
        #expect(text.contains(".accessibilityAction(named: GlamorText.string(.copy)) { Self.copy(text) }"))
        #expect(text.contains(".onCopyCommand { [NSItemProvider(object: text as NSString)] }"))
    }

    /// The chip sits beside the name when both fit, and under it when they do not; neither is cut.
    @Test func theChipMovesUnderTheNameWhenThereIsNoRoom() {
        func height(_ width: CGFloat) -> CGFloat {
            NSHostingView(rootView: CheckList([CheckItem(name: "Sensor may start", status: .passed, key: "sensor: permission")])
                .frame(width: width).fixedSize(horizontal: false, vertical: true)).fittingSize.height
        }
        #expect(height(200) >= height(400) + G.Height.line16, "wide \(height(400)), narrow \(height(200))")
    }
}
#endif
