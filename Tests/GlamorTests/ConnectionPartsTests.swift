#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The parts a connection page is made of: the back link with its crumb, the decision chain, the parent chain, the
/// explain box, and the sidebar place that is not built yet. The looks come from the approved connection screen
/// design (back 32 high in the link colour, "/" then the page's name; chain rows 16 icon, 12 apart; parents on a
/// 2 rail, 12 in, 6 apart; the explain box 10 by 12 on the sunken ground, radius 8). An icon beside words keeps
/// Glamor's `labelIcon` gap (8), not the drawing's 4 and 10.
struct ConnectionPartsTests {
    typealias C = GlamorTokens.Color

    static func pick(_ p: GlamorTokens.ColorPair, dark: Bool, high: Bool) -> (Double, Double, Double) {
        let c = dark ? (high ? p.increasedDark : p.dark) : (high ? p.increasedLight : p.light)
        return (c.red, c.green, c.blue)
    }

    static func ratio(_ a: GlamorTokens.ColorPair, on b: GlamorTokens.ColorPair, dark: Bool, high: Bool) -> Double {
        let x = ColorMeasure.luminance(pick(a, dark: dark, high: high)), y = ColorMeasure.luminance(pick(b, dark: dark, high: high))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    // MARK: Back link

    @Test func theBackLinkSaysWhereItGoes() {
        #expect(BackLink.spoken("Connections", language: "en") == "Back to Connections")
        #expect(BackLink.spoken("Sambungan", language: "id") == "Kembali ke Sambungan")
    }

    @Test func theBackLinkSizesComeFromTheTokens() {
        #expect(BackLink.minHeight == G.Height.control32)
        #expect(BackLink.iconGap == G.Space.labelIcon)
        #expect(BackLink.crumbGap == G.Space.s12)
        #expect(BackLink.ink == G.link)
    }

    @Test func theLinkReadsOnThePanel() {
        for (dark, high) in ColorMeasure.allModes {
            let value = Self.ratio(C.textLink, on: C.surfacePanel, dark: dark, high: high)
            #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
        }
    }

    /// One button named "Back to Connections", the page's name a heading, the "/" not read.
    @MainActor
    @Test func voiceOverReadsTheButtonAndTheHeading() async throws {
        let scene = HostedScene(BackLink("Connections", current: "Connection 12") {}, size: CGSize(width: 400, height: 52))
        await scene.settle()
        let button = try #require(scene.node(named: BackLink.spoken("Connections")), "the tree:\n\(scene.dump())")
        #expect(button.role == NSAccessibility.Role.button.rawValue, "the tree:\n\(scene.dump())")
        #expect(button.frame.height >= BackLink.minHeight - 1, "\(button.frame)")
        #expect(scene.node(named: "Connection 12") != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "/") == nil, "the slash is decoration:\n\(scene.dump())")
    }

    // MARK: Decision chain

    @Test func theDecidingStepTakesTheVerdictsColour() {
        #expect(DecisionChain.iconTone(.decided, verdict: .allowed) == G.ok)
        #expect(DecisionChain.iconTone(.decided, verdict: .denied) == G.danger)
        #expect(DecisionChain.iconTone(.checked, verdict: .allowed) == G.text3)
        #expect(DecisionChain.iconTone(.skipped, verdict: .denied) == G.text3)
        #expect(DecisionChain.titleTone(.skipped) == G.text2)
        #expect(DecisionChain.titleTone(.decided) == G.text)
    }

    @Test func theChainSizesComeFromTheTokens() {
        #expect(DecisionChain.rowGap == G.Space.s12)
        #expect(DecisionChain.iconSide == G.Icon.md)
        #expect(DecisionChain.iconGap == G.Space.labelIcon)
    }

    /// The deciding icon is a shape, 3:1 on a card; the muted icons and the skipped text are read, 4.5:1.
    @Test func theChainReadsOnACardInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            for tone in [C.success600, C.danger600] {
                let value = Self.ratio(tone, on: C.surfaceCard, dark: dark, high: high)
                #expect(value >= 3, "dark=\(dark) high=\(high) ratio=\(value)")
            }
            for ink in [C.textMuted, C.textSecondary] {
                let value = Self.ratio(ink, on: C.surfaceCard, dark: dark, high: high)
                #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
            }
        }
    }

    @Test func aStepSaysItsWordsAndWhetherItDecided() {
        let rule = DecisionStep(symbol: "nosign", title: "Rule 1 matched", detail: "Deny wget", key: "r-1", role: .decided)
        #expect(DecisionChain.spoken(rule) == "Rule 1 matched, Deny wget r-1")
        #expect(DecisionChain.spokenValue(rule, language: "en") == "decided here")
        #expect(DecisionChain.spokenValue(rule, language: "id") == "diputuskan di sini")
        let mode = DecisionStep(symbol: "shield", title: "The mode was not needed", role: .skipped)
        #expect(DecisionChain.spoken(mode) == "The mode was not needed")
        #expect(DecisionChain.spokenValue(mode, language: "en") == "")
    }

    @MainActor
    @Test func voiceOverReadsOneElementPerStep() async throws {
        let steps = [
            DecisionStep(symbol: "list.bullet", title: "No rule for curl", detail: "Your rules do not name it", role: .checked),
            DecisionStep(symbol: "shield", title: "Mode: Allow and log", role: .decided),
        ]
        let scene = HostedScene(DecisionChain(verdict: .allowed, steps: steps).frame(width: 360), size: CGSize(width: 400, height: 160))
        await scene.settle()
        let first = try #require(scene.node(named: DecisionChain.spoken(steps[0])), "the tree:\n\(scene.dump())")
        #expect(first.role == NSAccessibility.Role.staticText.rawValue, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: DecisionChain.spoken(steps[1])) != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "No rule for curl") == nil, "a title must not be a second element:\n\(scene.dump())")
    }

    // MARK: Parent chain

    @Test func theNameIsTheLastPartOfThePath() {
        #expect(ParentChain.name(of: "/usr/bin/bash") == "bash")
        #expect(ParentChain.name(of: "/home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker") == "Runner.Worker")
        #expect(ParentChain.name(of: "launchd") == "launchd")
        #expect(ParentChain.name(of: "/opt/tool/") == "tool")
    }

    @Test func anUnrecordedParentSaysSo() {
        #expect(ParentChain.spoken(.notRecorded, language: "en") == "(earlier not recorded)")
        #expect(ParentChain.spoken(.notRecorded, language: "id") == "(sebelumnya tidak tercatat)")
        #expect(ParentChain.spoken(.path("/usr/bin/bash"), language: "en") == "bash, /usr/bin/bash")
    }

    @Test func theParentSizesComeFromTheTokens() {
        #expect(ParentChain.railWidth == G.Line.strong)
        #expect(ParentChain.inset == G.Space.s12)
        #expect(ParentChain.rowGap == CGFloat(GlamorTokens.Length.space15))
        #expect(ParentChain.rail == G.border)
        #expect(ParentChain.pathInk == G.text3)
    }

    @MainActor
    @Test func voiceOverReadsOneElementPerParent() async throws {
        let entries: [ParentChain.Entry] = [.path("/usr/bin/bash"), .notRecorded]
        let scene = HostedScene(ParentChain(entries).frame(width: 300), size: CGSize(width: 340, height: 120))
        await scene.settle()
        #expect(scene.node(named: "bash, /usr/bin/bash") != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: ParentChain.spoken(.notRecorded)) != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "/usr/bin/bash") == nil, "the path must not be a second element:\n\(scene.dump())")
    }

    /// A long runner path wraps in its column, it is never cut.
    @MainActor
    @Test func aLongPathWraps() async throws {
        let path = "/home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker"
        let scene = HostedScene(ParentChain([.path(path)]).frame(width: 200).fixedSize(horizontal: false, vertical: true),
                                size: CGSize(width: 240, height: 200))
        await scene.settle()
        let node = try #require(scene.node(named: "Runner.Worker, " + path), "the tree:\n\(scene.dump())")
        #expect(node.frame.height > 2 * G.Height.line16, "the path should take more than one line: \(node.frame)")
    }

    // MARK: Explain box

    @Test func theExplainBoxSizesComeFromTheTokens() {
        #expect(ExplainBox.ground == G.subtle)
        #expect(ExplainBox.radius == G.Radius.r8)
        #expect(ExplainBox.verticalPadding == CGFloat(GlamorTokens.Length.space25))
        #expect(ExplainBox.horizontalPadding == G.Space.s12)
        #expect(ExplainBox.iconSide == G.Icon.md)
        #expect(ExplainBox.iconGap == G.Space.labelIcon)
        #expect(ExplainBox.linkMinHeight == G.Height.control24)
    }

    /// The words and the link on the sunken ground, the icon as a shape.
    @Test func theExplainBoxReadsInEveryMode() {
        for (dark, high) in ColorMeasure.allModes {
            for ink in [C.textPrimary, C.textSecondary, C.textLink] {
                let value = Self.ratio(ink, on: C.surfaceSunken, dark: dark, high: high)
                #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
            }
            let icon = Self.ratio(C.accentSubtleFg, on: C.surfaceSunken, dark: dark, high: high)
            #expect(icon >= 3, "dark=\(dark) high=\(high) ratio=\(icon)")
        }
    }

    @Test func theTitleAndTheTextAreReadTogether() {
        #expect(ExplainBox.spoken(title: "Address check", text: "No data goes out.") == "Address check. No data goes out.")
    }

    @MainActor
    @Test func voiceOverReadsTheWordsThenTheLink() async throws {
        let box = ExplainBox(symbol: "arrow.left.arrow.right", title: "Address check", text: "No data goes out.", link: "See the real connection") {}
        let scene = HostedScene(box.frame(width: 360), size: CGSize(width: 400, height: 140))
        await scene.settle()
        #expect(scene.node(named: "Address check. No data goes out.") != nil, "the tree:\n\(scene.dump())")
        let link = try #require(scene.node(named: "See the real connection"), "the tree:\n\(scene.dump())")
        #expect(link.role == NSAccessibility.Role.button.rawValue, "the tree:\n\(scene.dump())")
    }

    @MainActor
    @Test func aBoxWithoutALinkHasNoButton() async {
        let scene = HostedScene(ExplainBox(symbol: "questionmark.circle", title: "How sure is this name?", text: "Zoyya trusts the answer.").frame(width: 360),
                                size: CGSize(width: 400, height: 120))
        await scene.settle()
        #expect(!scene.dump().contains("AXButton"), "the tree:\n\(scene.dump())")
    }

    // MARK: A sidebar place that is not built yet

    @Test func aPlaceNotBuiltYetIsQuietAndSaysSoon() {
        let soon = SidebarItem("Reports", symbol: "doc.text", isSelected: false, isSoon: true) {}
        #expect(soon.titleInk == G.text2)
        #expect(soon.spokenValue == GlamorText.string(.markSoonSpoken))
        // Selected, it keeps the quiet label: the fill and the marker say it is chosen.
        let chosen = SidebarItem("Reports", symbol: "doc.text", isSelected: true, isSoon: true) {}
        #expect(chosen.titleInk == G.text2)
        let built = SidebarItem("Hosts", symbol: "server.rack", isSelected: true) {}
        #expect(built.titleInk == G.text)
        #expect(built.spokenValue == "")
    }

    @MainActor
    @Test func aPlaceNotBuiltYetIsStillAButtonThatSelects() async throws {
        var pressed = false
        let item = SidebarItem("Reports", symbol: "doc.text", isSelected: false, isSoon: true) { pressed = true }
        let scene = HostedScene(item.frame(width: 240), size: CGSize(width: 260, height: 40))
        await scene.settle()
        let node = try #require(scene.node(named: "Reports"), "the tree:\n\(scene.dump())")
        #expect(node.role == NSAccessibility.Role.button.rawValue, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: GlamorText.string(.markSoon)) == nil, "the word is read as the row's value:\n\(scene.dump())")
        #expect(scene.press(node), "the tree:\n\(scene.dump())")
        #expect(pressed)
    }

    // MARK: Text grows, never cut

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// At the largest text sizes every line wraps: no part cuts a heading, a link or a label with an ellipsis.
    @Test func noPartCutsItsText() throws {
        for file in ["BackLink", "DecisionChain", "ParentChain", "ExplainBox"] {
            let text = try source("Sources/Glamor/Text/\(file).swift")
            #expect(!text.contains("lineLimit("), "\(file) limits its lines")
            #expect(!text.contains("truncationMode("), "\(file) truncates")
        }
        let link = try source("Sources/Glamor/Text/ExplainBox.swift")
        #expect(link.components(separatedBy: "Text(link)").dropFirst().allSatisfy { $0.prefix(120).contains("fixedSize(horizontal: false, vertical: true)") },
                "the explain box link must wrap")
    }

    /// A path breaks after "/" and "." (a zero-width space there), so Text never has to hyphenate inside a name.
    @Test func aPathBreaksAtSlashesAndDotsOnly() {
        let zw = "\u{200B}"
        #expect(ParentChain.breakable("/usr/bin/bash") == "/\(zw)usr/\(zw)bin/\(zw)bash")
        #expect(ParentChain.breakable("bin/Runner.Worker") == "bin/\(zw)Runner.\(zw)Worker")
        #expect(ParentChain.breakable("bin/Runner.Worker").replacingOccurrences(of: zw, with: "") == "bin/Runner.Worker")
        let text = (try? source("Sources/Glamor/Text/ParentChain.swift")) ?? ""
        #expect(text.contains("Text(Self.breakable(path))"), "the drawn path uses the break points")
    }

    /// On iOS at the accessibility sizes the word Soon moves under the name, so the name keeps its whole width.
    @Test func soonMovesUnderTheNameAtAccessibilitySizes() throws {
        let ios = try source("Sources/Glamor/iOS/SidebarItem+iOS.swift")
        #expect(ios.contains("typeSize.isAccessibilitySize"))
        #expect(ios.contains("VStack(alignment: .leading"))
    }

    /// The explain box's words and link stack, each at its full height: the column and the link button keep their
    /// ideal height, and nothing moves the link over the words.
    @Test func theExplainBoxLinkStacksUnderTheWords() throws {
        let text = try source("Sources/Glamor/Text/ExplainBox.swift")
        let start = try #require(text.range(of: "public var body: some View"))
        let body = String(text[start.lowerBound...].prefix(900))
        #expect(body.contains("if let link, let action { linkButton(link, action: action).fixedSize(horizontal: false, vertical: true) }"))
        #expect(body.contains(".fixedSize(horizontal: false, vertical: true)\n            .frame(maxWidth: .infinity, alignment: .leading)"),
                "the column keeps its full height")
        #expect(!text.contains(".overlay(") && !text.contains(".offset("), "nothing is laid over the words")
        #expect(text.components(separatedBy: "Text(text)").dropFirst().allSatisfy { $0.prefix(120).contains("fixedSize(horizontal: false, vertical: true)") })
    }

    /// The process name breaks at "." like the path, so "Runner.Worker" never hyphenates.
    @Test func theNameUsesTheBreakPointsToo() throws {
        let text = try source("Sources/Glamor/Text/ParentChain.swift")
        #expect(text.contains("Text(Self.breakable(Self.name(of: path)))"))
        #expect(!text.contains("Text(Self.name(of: path))"))
    }

    /// The drawn path holds zero-width spaces, so it is not selectable; "Copy" in its context menu (and as a VoiceOver
    /// action) copies the raw path.
    @Test func copyingAPathGivesTheRawPath() throws {
        let text = try source("Sources/Glamor/Text/ParentChain.swift")
        for line in text.components(separatedBy: "\n") where line.contains("Text(Self.breakable(") {
            #expect(!line.contains("textSelection"), "a broken-up text is selectable: \(line)")
        }
        #expect(!text.contains("textSelection(.enabled)"))
        #expect(text.contains("ParentChain.copy(path)"), "the copy action copies the raw path")
        #expect(!text.contains("copy(Self.breakable") && !text.contains("copy(breakable"))
        #expect(text.contains(".contextMenu"))
        #expect(ParentChain.copyText(.path("/usr/bin/bash")) == "/usr/bin/bash")
        #expect(ParentChain.copyText(.notRecorded) == nil)
    }
}
#endif
