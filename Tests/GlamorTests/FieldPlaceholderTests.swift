#if os(macOS)
import AppKit
import Observation
import SwiftUI
import Testing
@testable import Glamor

/// GL103 and GL104 (kind 3, integration): each text field of the kit that has a placeholder, mounted in a real `NSHostingView` inside a
/// real `NSWindow`, and the colour its placeholder is given read off the real `NSTextField`, in the four modes. A source-text test could
/// not catch this defect: GL18's text test passed while the real window drew the system grey (1.65:1 light, 1.18:1 dark), because SwiftUI
/// drops a colour set on the prompt, and `TextFieldBox` never set one at all. The picture of the real window is the window check
/// (`scripts/check-window.sh`, line "placeholder").
/// macOS only: the system placeholder colour is drawn by AppKit's text field cell; the iOS fields have no such cell.
@MainActor
struct FieldPlaceholderTests {
    @Observable @MainActor final class Model { var text = "" }

    private struct SearchBarHarness: View {
        @Bindable var model: Model
        var body: some View { SearchBar(placeholder: "Search hosts", text: $model.text).padding(12) }
    }

    private struct FilterFieldHarness: View {
        @Bindable var model: Model
        var body: some View { FilterField(placeholder: "Search hosts", text: $model.text).padding(12) }
    }

    private struct TextFieldBoxHarness: View {
        @Bindable var model: Model
        var secure = false
        var body: some View { TextFieldBox(placeholder: "Search hosts", text: $model.text, secure: secure, label: "Hosts").padding(12) }
    }

    /// The fields under test. `secureTextFieldBox` is the `SecureField` branch of `TextFieldBox`.
    enum Kind: CaseIterable, CustomTestStringConvertible {
        case searchBar, filterField, textFieldBox, secureTextFieldBox
        var testDescription: String {
            switch self {
            case .searchBar: "SearchBar"
            case .filterField: "FilterField"
            case .textFieldBox: "TextFieldBox"
            case .secureTextFieldBox: "TextFieldBox secure"
            }
        }
    }

    nonisolated static let kinds: [Kind] = Kind.allCases

    private func textFields(in view: NSView) -> [NSTextField] {
        ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap { textFields(in: $0) }
    }

    private func mount(_ kind: Kind, _ model: Model, size: CGSize = CGSize(width: 320, height: 80)) async -> any FieldScene {
        let scene: any FieldScene = switch kind {
        case .searchBar: HostedScene(SearchBarHarness(model: model), size: size)
        case .filterField: HostedScene(FilterFieldHarness(model: model), size: size)
        case .textFieldBox: HostedScene(TextFieldBoxHarness(model: model), size: size)
        case .secureTextFieldBox: HostedScene(TextFieldBoxHarness(model: model, secure: true), size: size)
        }
        await scene.settleScene()
        await scene.settleScene()
        return scene
    }

    /// The real `NSTextField` of a mounted scene (the one that has a placeholder).
    private func realField(_ scene: any FieldScene) throws -> NSTextField {
        try #require(textFields(in: scene.hostView).first { $0.placeholderAttributedString != nil || $0.placeholderString != nil },
                     "the window holds no text field with a placeholder")
    }

    /// The colour the field's cell will draw its placeholder in, or a message for why there is none.
    private func drawnColour(_ scene: any FieldScene) -> Result<NSColor, PlaceholderProblem> {
        guard let field = textFields(in: scene.hostView).first(where: { $0.placeholderAttributedString != nil || $0.placeholderString != nil }) else {
            return .failure(PlaceholderProblem("the window holds no text field with a placeholder"))
        }
        guard let placeholder = field.placeholderAttributedString else { return .failure(PlaceholderProblem("the field has no attributed placeholder: the cell draws the system grey")) }
        guard placeholder.string == "Search hosts" else { return .failure(PlaceholderProblem("the placeholder reads \"\(placeholder.string)\"")) }
        guard let drawn = placeholder.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor else {
            return .failure(PlaceholderProblem("the placeholder has no colour of its own: the cell draws the system grey"))
        }
        return .success(drawn)
    }

    private func expectToken(_ drawn: NSColor, dark: Bool, high: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
        let want = ColorMeasure.rgb(G.placeholder, dark: dark, high: high)
        let got = ColorMeasure.rgb(Color(nsColor: drawn), dark: dark, high: high)
        #expect(abs(got.0 - want.0) < 0.004 && abs(got.1 - want.1) < 0.004 && abs(got.2 - want.2) < 0.004,
                "dark=\(dark) high=\(high): drawn \(got), G.placeholder \(want)", sourceLocation: sourceLocation)
        #expect(ColorMeasure.ratio(Color(nsColor: drawn), G.field, dark: dark, high: high) >= 4.5, "dark=\(dark) high=\(high)", sourceLocation: sourceLocation)
    }

    @Test(arguments: FieldPlaceholderTests.kinds, ColorMeasure.allModes) func thePlaceholderCellIsGivenThePlaceholderToken(kind: Kind, mode: (Bool, Bool)) async throws {
        let (dark, high) = mode
        let scene = await mount(kind, Model())
        switch drawnColour(scene) {
        case .success(let drawn): expectToken(drawn, dark: dark, high: high)
        case .failure(let problem): Issue.record("\(kind.testDescription): \(problem.message)")
        }
    }

    /// Clearing the field and typing again must not give the cell its system colour back: SwiftUI updates the field when the text
    /// changes, and the colour was set on the cell once.
    @Test(arguments: FieldPlaceholderTests.kinds) func theColourSurvivesTypingAndClearing(kind: Kind) async throws {
        let model = Model()
        let scene = await mount(kind, model)
        for text in ["h", "host", "", "x", ""] {
            model.text = text
            await scene.settleScene()
            await scene.settleScene()
        }
        switch drawnColour(scene) {
        case .success(let drawn):
            for (dark, high) in ColorMeasure.allModes { expectToken(drawn, dark: dark, high: high) }
        case .failure(let problem): Issue.record("\(kind.testDescription) after typing and clearing: \(problem.message)")
        }
    }

    /// GL104 review, medium 2: the typing test above goes through SwiftUI, whose update repaints anyway, so it cannot tell whether the
    /// watcher works. This one sets the placeholder on the real `NSTextField` itself, the way SwiftUI's own update does, with nothing
    /// else touched: only the watcher can give the cell the colour back.
    @Test(arguments: FieldPlaceholderTests.kinds) func theColourComesBackWhenTheFieldIsGivenItsPlaceholderAgain(kind: Kind) async throws {
        let scene = await mount(kind, Model())
        let field = try realField(scene)
        field.placeholderString = "Search hosts"
        await scene.settleScene()
        switch drawnColour(scene) {
        case .success(let drawn):
            for (dark, high) in ColorMeasure.allModes { expectToken(drawn, dark: dark, high: high) }
        case .failure(let problem): Issue.record("\(kind.testDescription) after the placeholder was set on the field: \(problem.message)")
        }
    }

    /// GL104 review, medium 1: a field that is laid out late (a lazy sidebar or list row, a sheet that animates in, a heavy first
    /// frame) must still end in the token. The window starts at zero size, so the field has no frame; a second later it is laid out.
    @Test(arguments: FieldPlaceholderTests.kinds) func aFieldLaidOutAfterASecondEndsInThePlaceholderToken(kind: Kind) async throws {
        let scene = await mount(kind, Model(), size: .zero)
        try await Task.sleep(for: .seconds(1))
        scene.resize(CGSize(width: 320, height: 80))
        await scene.settleScene()
        await scene.settleScene()
        switch drawnColour(scene) {
        case .success(let drawn):
            for (dark, high) in ColorMeasure.allModes { expectToken(drawn, dark: dark, high: high) }
        case .failure(let problem): Issue.record("\(kind.testDescription) laid out after a second: \(problem.message)")
        }
    }

    /// GL104 review, medium 1: the window changes appearance while the field is mounted (the theme switch, Increase contrast). The
    /// colour the cell resolves in the window's own effective appearance must be the token's value in that appearance each time.
    @Test(arguments: FieldPlaceholderTests.kinds) func aLiveAppearanceFlipRepaintsThePlaceholder(kind: Kind) async throws {
        let scene = await mount(kind, Model())
        let field = try realField(scene)
        for name: NSAppearance.Name in [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua, .aqua] {
            scene.window.appearance = NSAppearance(named: name)
            await scene.settleScene()
            let drawn = try #require(field.placeholderAttributedString?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor,
                                     "\(kind.testDescription) \(name.rawValue): the cell has no colour of its own")
            var got = (0.0, 0.0, 0.0), want = (0.0, 0.0, 0.0)
            field.effectiveAppearance.performAsCurrentDrawingAppearance {
                let a = drawn.usingColorSpace(.sRGB)!, b = NSColor(G.placeholder).usingColorSpace(.sRGB)!
                got = (Double(a.redComponent), Double(a.greenComponent), Double(a.blueComponent))
                want = (Double(b.redComponent), Double(b.greenComponent), Double(b.blueComponent))
            }
            #expect(abs(got.0 - want.0) < 0.004 && abs(got.1 - want.1) < 0.004 && abs(got.2 - want.2) < 0.004,
                    "\(kind.testDescription) \(name.rawValue): cell resolves \(got), G.placeholder \(want)")
        }
    }
}

private struct PlaceholderProblem: Error { let message: String; init(_ message: String) { self.message = message } }

/// What the tests need of a hosted scene, whatever its root view.
@MainActor
protocol FieldScene {
    var hostView: NSView { get }
    var window: NSWindow { get }
    func settleScene() async
    func resize(_ size: CGSize)
}

extension HostedScene: FieldScene {
    var hostView: NSView { host }
    func settleScene() async { await settle() }
    func resize(_ size: CGSize) {
        window.setContentSize(size)
        host.frame = CGRect(origin: .zero, size: size)
    }
}
#endif
