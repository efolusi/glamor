#if os(macOS)
import Foundation
import Testing

/// the four AppKit-drawn controls (Deploy glass button, segmented control, theme switch, search field) are pictured in a
/// real window by `scripts/check-window.sh` (the `picture` mode of scripts/window/WindowCheck.swift) and compared with the PNGs
/// in Tests/GlamorTests/Baselines. The window check itself is a manual sitting and needs a logged-in Mac; these tests keep the
/// gallery scene, the check, the run lines, the baselines and the README from drifting apart, and run on every `swift test`.
/// iOS: skipped. The controls are macOS-only (AppKit) and the window check is a Mac tool, so the file is `#if os(macOS)`.
struct AppKitPictureTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func theGalleryHasASceneWithTheFourControlsHeldStill() throws {
        let all = try read("Sources/GlamorGallery/Scenes/GalleryScenes.swift")
        #expect(all.contains("static let all = [components, sidebarA, sidebarB, profile, marks, verdict, fold, detail, readout, connection, live, checks, isometric, appKit]"))
        #expect(all.contains(#"GalleryScene(name: "appkit", size: CGSize(width: 460, height: 150)"#))
        let scene = try read("Sources/GlamorGallery/Scenes/AppKitScene.swift")
        for control in [".glassMainAction()", "SegmentedControl(", "ThemeSwitch(", "SearchBar("] {
            #expect(scene.contains(control), "the scene lacks \(control)")
        }
        #expect(scene.contains("ClearFirstResponder"), "the picture must show no focus ring and no caret")
    }

    @Test func theWindowCheckHasAPictureModeAndAListForTheScene() throws {
        let check = try read("scripts/window/WindowCheck.swift")
        #expect(check.contains(#""appkit": SceneSpec(name: "appkit""#))
        #expect(check.contains(#"case "picture":"#))
        #expect(check.contains("pictureMode"))
        #expect(check.contains(#"check("picture-still""#), "two captures of the still window must agree")
        #expect(check.contains(#"check("picture-drawn""#), "each control's box must hold drawing, not one flat colour")
        #expect(check.contains(#"check("picture-baseline""#))
    }

    /// The window check is one file compiled by itself, so it holds its own copy of the two numbers of `SnapshotBaseline`.
    @Test func thePictureThresholdIsTheSnapshotThreshold() throws {
        let check = try read("scripts/window/WindowCheck.swift")
        #expect(check.contains("let pictureChannelTolerance = \(SnapshotBaseline.channelTolerance)"))
        #expect(check.contains("let pictureDifferingShare = \(SnapshotBaseline.differingShare)"))
    }

    @Test func theScriptTakesTheSceneInLightAndDark() throws {
        let script = try read("scripts/check-window.sh")
        let start = try #require(script.range(of: "\nscene appkit\n"))
        let lines = script[start.upperBound...].split(separator: "\n").prefix { !$0.hasPrefix("scene ") && !$0.hasPrefix("echo") }
        let runs = lines.filter { $0.hasPrefix("run ") }
        #expect(runs.count == 2)
        #expect(runs.contains { $0.contains(" picture ") && $0.contains("--appearance light") })
        #expect(runs.contains { $0.contains(" picture ") && $0.contains("--appearance dark") })
    }

    @Test func aBaselineIsStoredForEachModeAndIsNotOneFlatColour() throws {
        for mode in ["light", "dark"] {
            let url = SnapshotBaseline.baselines.appendingPathComponent("mac-appkit-\(mode).png")
            let png = try #require(try? Data(contentsOf: url), "mac-appkit-\(mode).png is missing")
            let picture = try SnapshotBaseline.pixels(of: png)
            #expect(picture.width > 400 && picture.height > 100)
            // The failure this guards against: a window that drew the controls empty is a flat panel.
            let ground = picture.bytes[0..<4]
            var different = 0
            for pixel in 0..<(picture.width * picture.height) {
                let offset = pixel * 4
                if (0..<4).contains(where: { abs(Int(picture.bytes[offset + $0]) - Int(ground[ground.startIndex + $0])) > SnapshotBaseline.channelTolerance }) {
                    different += 1
                }
            }
            #expect(Double(different) / Double(picture.width * picture.height) > 0.05, "mac-appkit-\(mode) looks empty")
        }
    }

    @Test func theBaselinesReadmeListsTheFourControlsAsCovered() throws {
        let readme = try read("Tests/GlamorTests/Baselines/README.md")
        #expect(readme.contains("mac-appkit-light.png") && readme.contains("mac-appkit-dark.png"))
        #expect(!readme.contains("Nothing tests how those four look"), "the README must stop saying the four are untested")
        for control in ["SearchBar", "glassMainAction", "SegmentedControl", "ThemeSwitch"] {
            #expect(readme.contains(control), "the README does not list \(control)")
        }
    }

    @Test func theReleaseGateRunsTheWindowCheckThatHoldsThePictures() throws {
        let gate = try read("scripts/release-gate.sh")
        #expect(gate.contains("step window-check scripts/check-window.sh"))
        let readme = try read("Tests/GlamorTests/Baselines/README.md")
        #expect(readme.contains("scripts/check-window.sh") && readme.contains("release-gate"))
    }
}
#endif
