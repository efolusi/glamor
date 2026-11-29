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

    private func mount(_ kind: Kind, _ model: Model) async -> any FieldScene {
        let size = CGSize(width: 320, height: 80)
        switch kind {
        case .searchBar: let scene = HostedScene(SearchBarHarness(model: model), size: size); await scene.settle(); await scene.settle(); return scene
        case .filterField: let scene = HostedScene(FilterFieldHarness(model: model), size: size); await scene.settle(); await scene.settle(); return scene
        case .textFieldBox: let scene = HostedScene(TextFieldBoxHarness(model: model), size: size); await scene.settle(); await scene.settle(); return scene
        case .secureTextFieldBox: let scene = HostedScene(TextFieldBoxHarness(model: model, secure: true), size: size); await scene.settle(); await scene.settle(); return scene
        }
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
}

private struct PlaceholderProblem: Error { let message: String; init(_ message: String) { self.message = message } }

/// What the tests need of a hosted scene, whatever its root view.
@MainActor
protocol FieldScene {
    var hostView: NSView { get }
    func settleScene() async
}

extension HostedScene: FieldScene {
    var hostView: NSView { host }
    func settleScene() async { await settle() }
}
#endif
