#if os(macOS)
import AppKit
import Glamor
import SwiftUI
import Testing
@testable import GlamorGallery

/// The gallery used to run `components` for a `--scene=name` and for a `--scene` with no word after it, so a
/// mistyped launch looked like a pass. Every argument that starts with `--scene` now names a scene or is refused.
struct GalleryOptionsTests {
    private let binary = "GlamorGallery"

    @Test func noSceneArgumentIsAbsent() {
        #expect(SceneArgument.parse([binary]) == .absent)
        #expect(SceneArgument.parse([binary, "--appearance", "dark"]) == .absent)
    }

    @Test func aSceneNameIsTheNextWord() {
        #expect(SceneArgument.parse([binary, "--scene", "components"]) == .name("components"))
        #expect(SceneArgument.parse([binary, "--appearance", "dark", "--scene", "components"]) == .name("components"))
    }

    @Test func aSceneNameCanFollowAnEqualsSign() {
        #expect(SceneArgument.parse([binary, "--scene=components"]) == .name("components"))
    }

    @Test func aSceneFlagWithNoWordIsMalformed() {
        #expect(SceneArgument.parse([binary, "--scene"]) == .malformed("--scene"))
        #expect(SceneArgument.parse([binary, "--scene="]) == .malformed("--scene="))
    }

    @Test func aSceneFlagFollowedByAnotherFlagIsMalformed() {
        #expect(SceneArgument.parse([binary, "--scene", "--appearance", "dark"]) == .malformed("--scene"))
    }

    @Test func anotherSpellingThatStartsWithSceneIsMalformed() {
        #expect(SceneArgument.parse([binary, "--scenes", "components"]) == .malformed("--scenes"))
    }

    // MARK: Scenes and their window-check lists

    @Test func theMarksSceneIsOneLineInAll() {
        #expect(GalleryScenes.all.map(\.name) == ["components", "sidebar-a", "sidebar-b", "profile", "marks", "verdict", "fold", "detail", "readout", "connection", "live", "checks", "isometric", "appkit"])
        #expect(GalleryScenes.named("marks") != nil)
        #expect(GalleryScenes.fallback.name == "components", "no --scene still shows the components scene")
    }

    /// The protected mark, a checkbox off and on, and the destructive button are in the gallery, under the marks.
    @MainActor @Test func theMarksSceneShowsTheSmallParts() async {
        let scene = HostedScene(MarksScene(), size: CGSize(width: 460, height: 340))
        await scene.settle()
        #expect(scene.node(named: ProtectedMark().label) != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: Words.text("toggle.title"), role: .checkBox)?.value == "0", "the tree:\n\(scene.dump())")
        #expect(scene.node(named: Words.text("switch.title"), role: .checkBox)?.value == "1", "the tree:\n\(scene.dump())")
        #expect(scene.node(named: Words.text("action.remove"), role: .button) != nil, "the tree:\n\(scene.dump())")
    }

    /// A scene the gallery can show with no list in the window check would stop `check-window.sh` with "unknown scene".
    @Test func everyGallerySceneHasAListInTheWindowCheck() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let check = try String(contentsOf: root.appendingPathComponent("scripts/window/WindowCheck.swift"), encoding: .utf8)
        for scene in GalleryScenes.all {
            #expect(check.contains("\"\(scene.name)\": SceneSpec(name: \"\(scene.name)\""), "\(scene.name) has no SceneSpec in WindowCheck.swift")
        }
    }

    /// `--accent olive` draws the gallery in the olive sample theme, so a window check can picture it.
    @Test func theAccentArgumentPicksATheme() {
        #expect(AccentArgument.parse([binary]) == nil)
        #expect(AccentArgument.parse([binary, "--accent", "olive"]) == AccentArgument.olive)
        #expect(AccentArgument.parse([binary, "--accent", "copper"]) == .copper)
    }

    /// The gallery logs the ring colour it draws, so the window check reads the theme's own ring, in every mode.
    @Test func theGalleryNamesItsRingColour() {
        #expect(AccentArgument.focusHex(.copper, dark: false, increased: false) == "#7A4E2B")
        #expect(AccentArgument.focusHex(.copper, dark: true, increased: true) == "#DBA582")
        let olive = AccentArgument.olive.family.focus
        #expect(AccentArgument.focusHex(AccentArgument.olive, dark: true, increased: false)
                == String(format: "#%02X%02X%02X", Int((olive.dark.red * 255).rounded()), Int((olive.dark.green * 255).rounded()), Int((olive.dark.blue * 255).rounded())))
        #expect(AccentArgument.focusHex(AccentArgument.olive, dark: false, increased: false) != "#7A4E2B")
    }
}
#endif
