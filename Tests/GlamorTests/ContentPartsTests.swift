#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The Mac parts that hold a page's words: page and section, labels, rows, empty and error states, output, the progress bar and the
/// sheet. Mounted and read from the accessibility tree and the laid-out frames.
@MainActor
struct ContentPartsTests {
    private func mount<V: View>(_ view: V, _ size: CGSize = CGSize(width: 400, height: 200)) async -> HostedScene<V> {
        let scene = HostedScene(view, size: size)
        await scene.settle()
        return scene
    }

    private func names<V: View>(_ scene: HostedScene<V>) -> [String] { scene.nodes().map(\.name).filter { !$0.isEmpty } }

    // MARK: Page

    @Test func aPageIsAtMost1280WideCentredWithItsSectionsApart() async throws {
        let page = Page { Text(verbatim: "First"); Text(verbatim: "Second") }
        let scene = await mount(page, CGSize(width: 1600, height: 400))
        let first = try #require(scene.node(named: "First"), "the tree:\n\(scene.dump())")
        let second = try #require(scene.node(named: "Second"), "the tree:\n\(scene.dump())")
        #expect(abs(first.frame.minX - ((1600 - 1280) / 2 + 32)) < 1, "\(first.frame)")
        #expect(abs(second.frame.minY - first.frame.maxY - 24) < 1, "\(first.frame) \(second.frame)")
    }

    @Test func aSectionHasItsLinkAtTheRightAndItsContent16Below() async throws {
        let section = PageSection(title: "Hosts", subtitle: "2 running", trailing: { LinkButton(title: "View all 4") {} }, content: { Text(verbatim: "web-1") })
        let scene = await mount(section)
        let title = try #require(scene.node(named: "Hosts"), "the tree:\n\(scene.dump())")
        let line = try #require(scene.node(named: "2 running"), "the tree:\n\(scene.dump())")
        let link = try #require(scene.node(named: "View all 4", role: .button), "the tree:\n\(scene.dump())")
        let content = try #require(scene.node(named: "web-1"), "the tree:\n\(scene.dump())")
        #expect(abs(link.frame.maxX - 400) < 1, "\(link.frame)")
        #expect(abs(link.frame.minY - title.frame.minY) < 4, "the link sits on the title's line: \(link.frame) \(title.frame)")
        #expect(abs(content.frame.minY - line.frame.maxY - 16) < 1, "\(line.frame) \(content.frame)")
    }

    @Test func aSectionTitleReadsItsCountAndItsLineOnlyWhenItHasThem() async {
        let full = await mount(SectionTitle("Hosts", detail: "12", subtitle: "All reachable"))
        #expect(names(full) == ["Hosts", "12", "All reachable"], "the tree:\n\(full.dump())")
        let bare = await mount(SectionTitle("Hosts"))
        #expect(names(bare) == ["Hosts"], "the tree:\n\(bare.dump())")
    }

    /// Titles are headings, so VoiceOver jumps from one to the next. The window check reads a heading the same two ways.
    @Test func everyTitleIsReadAsAHeading() async throws {
        func isHeading<V: View>(_ view: V, _ name: String) async throws -> Bool {
            let scene = await mount(view, CGSize(width: 600, height: 400))
            let node = try #require(scene.nodes().first { $0.name.caseInsensitiveCompare(name) == .orderedSame }, "the tree:\n\(scene.dump())")
            let selector = NSSelectorFromString("accessibilityRoleDescription")
            let words = node.element.responds(to: selector) ? node.element.perform(selector)?.takeUnretainedValue() as? String : nil
            return node.role == "AXHeading" || words == "heading"
        }
        #expect(try await isHeading(SectionTitle("Hosts"), "Hosts"))
        #expect(try await isHeading(CardSectionLabel("Production"), "Production"))
        #expect(try await isHeading(ListSectionLabel("Production"), "Production"))
        #expect(try await isHeading(EmptyState(symbol: "shippingbox", title: "No jobs"), "No jobs"))
        #expect(try await isHeading(SheetLayout(symbol: "key", title: "New Secret", content: { EmptyView() }, buttons: { EmptyView() }), "New Secret"))
    }

    // MARK: Labels in capitals

    private func picture(_ view: some View, language: String) throws -> Data {
        let renderer = ImageRenderer(content: view.environment(\.locale, Locale(identifier: language)))
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        return try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    }

    /// The system puts the label in capitals by the rules of the person's language: a Turkish i keeps its dot.
    @Test func aGroupsLabelIsPutInCapitalsForThePersonsLanguage() throws {
        #expect(try picture(ListSectionLabel("istanbul"), language: "tr") == picture(ListSectionLabel("İSTANBUL"), language: "tr"))
        #expect(try picture(CardSectionLabel("istanbul"), language: "tr") == picture(CardSectionLabel("İSTANBUL"), language: "tr"))
        #expect(try picture(CardSectionLabel("Production"), language: "en") == picture(CardSectionLabel("PRODUCTION"), language: "en"))
        #expect(try picture(CardSectionLabel("Production"), language: "en") != picture(CardSectionLabel("Staging"), language: "en"), "the pictures hold the words")
    }

    // MARK: Rows and states

    @Test func anInfoRowIs40HighWithItsValueAtTheRight() async throws {
        let row = InfoRow("Port", "5432")
        let scene = await mount(row)
        let label = try #require(scene.node(named: "Port"), "the tree:\n\(scene.dump())")
        let value = try #require(scene.node(named: "5432"), "the tree:\n\(scene.dump())")
        #expect(abs(label.frame.minX - 16) < 1, "\(label.frame)")
        #expect(abs(value.frame.maxX - (400 - 16)) < 1, "\(value.frame)")
        #expect(abs(NSHostingView(rootView: row).fittingSize.height - 40) < 0.5)
    }

    @Test func anEmptyStateReadsItsWordsAndItsActionAndNotItsSymbol() async throws {
        let full = await mount(EmptyState(symbol: "shippingbox", title: "No jobs", message: "Start one.") { Button("New Job") {} },
                               CGSize(width: 600, height: 400))
        #expect(names(full) == ["No jobs", "Start one.", "New Job"], "the tree:\n\(full.dump())")
        let bare = await mount(EmptyState(symbol: "shippingbox", title: "No jobs"), CGSize(width: 600, height: 400))
        #expect(names(bare) == ["No jobs"], "no empty line for a missing message:\n\(bare.dump())")
    }

    @Test func anErrorBannerSaysItIsAnErrorThenItsTitleAndACleanHint() async {
        let scene = await mount(ErrorBanner(title: "Not saved", hint: "\u{1B}[31mThe server said no"))
        #expect(names(scene) == [GlamorText.string(.error), "Not saved", "The server said no"], "the tree:\n\(scene.dump())")
        let bare = await mount(ErrorBanner(title: "Not saved", hint: nil))
        #expect(names(bare) == [GlamorText.string(.error), "Not saved"], "the tree:\n\(bare.dump())")
    }

    @Test func aQuietLineKeepsARowsHeight() async {
        let scene = await mount(QuietLine("Nothing is running."))
        #expect(names(scene) == ["Nothing is running."], "the tree:\n\(scene.dump())")
        #expect(NSHostingView(rootView: QuietLine("Nothing is running.")).fittingSize.height >= 40)
    }

    @Test func outputIsShownWithoutEscapeCodesAndWithoutItsLastLineBreak() async {
        let scene = await mount(OutputText(text: "\u{1B}[32mok\u{1B}[0m\nline two\n"))
        #expect(names(scene) == ["ok\nline two"], "the tree:\n\(scene.dump())")
    }

    /// Blocks of text stay whole steps of 4 high, and a heavier weight never makes a line taller. The exact line needs macOS 26.
    @Test(.enabled(if: GlassPath.systemHasGlass)) func aTextStylesLineIsAsHighAsItSaysAtEveryWeight() {
        func height(_ style: TextStyle) -> CGFloat { NSHostingView(rootView: Text(verbatim: "Hosts").textStyle(style)).fittingSize.height }
        for (style, line) in [(TextStyle.titleL, 24), (.titleS, 20), (.body, 16), (.small, 16), (.mono, 16)] as [(TextStyle, CGFloat)] {
            #expect(abs(height(style) - line) <= 1, "\(height(style)), not \(line)")
            #expect(height(style.weight(.bold)) == height(style))
        }
    }

    // MARK: ProgressBar

    /// A screen reader hears what the bar is and how far it is; a value outside 0…1 is read as it is drawn.
    @Test(arguments: [(0.6, 60), (0, 0), (1, 100), (-1, 0), (2, 100)] as [(Double, Int)])
    func aProgressBarIsAProgressIndicatorWithItsPercent(value: Double, percent: Int) async throws {
        let scene = await mount(ProgressBar(value: value))
        let bar = try #require(scene.nodes().first { $0.role == NSAccessibility.Role.progressIndicator.rawValue }, "the tree:\n\(scene.dump())")
        #expect(bar.value == GlamorText.string(.percent, percent), "the tree:\n\(scene.dump())")
    }

    // MARK: Sheet

    @Test func aSheetIsAsWideAsAskedAndTheFileEditorOpensAt520By480() {
        let sheet = SheetLayout(symbol: "key", title: "New Secret", width: 520, content: { Text(verbatim: "Name") }, buttons: { Button("Save") {} })
        #expect(abs(NSHostingView(rootView: sheet).fittingSize.width - 520) < 1)
        #expect(SheetResize.editFile == SheetResize(min: CGSize(width: 520, height: 320), ideal: CGSize(width: 520, height: 480)))
    }

    /// A body taller than the window scrolls: the title above it, what a save said and the buttons below it stay in view.
    @Test func aTallSheetKeepsItsTitleStatusAndButtonsInView() async throws {
        let sheet = SheetLayout(symbol: "key", title: "Edit Host", subtitle: nil, resize: nil) {
            ForEach(0..<60, id: \.self) { Text(verbatim: "Field \($0)") }
        } status: { Text(verbatim: "Not saved") } buttons: { Button("Save") {} }
        let scene = await mount(sheet, CGSize(width: 520, height: 400))
        let shown = CGRect(x: 0, y: 0, width: 520, height: 400)
        for name in ["Edit Host", "Not saved", "Save"] {
            let node = try #require(scene.node(named: name), "the tree:\n\(scene.dump())")
            #expect(shown.contains(node.frame), "\(name) \(node.frame)")
        }
    }
}
#endif
