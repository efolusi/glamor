import SwiftUI
import Testing
@testable import Glamor

/// The isometric scene's drawing rules, read from its geometry: a link lies on the ground along the two ground axes, from the
/// centre of one part to the centre of another, under both; it meets no other part; and enough of it shows to be seen as a link.
/// These tests run on both systems; the colours and the mounted ones below are the Mac's.
@MainActor
struct IsometricSceneTests {
    typealias Variant = IsometricScene.Variant

    /// What each link joins: the source, and the part its variant ends at.
    private func targets(_ variant: Variant) -> [SceneBox] {
        switch variant {
        case .allowed: [ScenePlan.destination]
        case .denied: [ScenePlan.stop(y: 35)]
        case .mixed: [ScenePlan.destination, ScenePlan.stop(y: 44)]
        case .empty: []
        case .stopped: [ScenePlan.sill(.off)]
        case .warning: [ScenePlan.sill(.warn)]
        }
    }

    /// Points along a link, `step` apart, from its start to its end.
    private func samples(_ link: SceneLink, step: Double = 0.1) -> [ScenePoint] {
        var all: [ScenePoint] = []
        for (a, b) in zip(link.points, link.points.dropFirst()) {
            let count = Int(((abs(b.x - a.x) + abs(b.y - a.y)) / step).rounded())
            for i in 0..<count {
                let t = (Double(i) + 0.5) / Double(count)
                all.append(ScenePoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, z: a.z))
            }
        }
        return all
    }

    private func covers(_ box: SceneBox, _ p: ScenePoint) -> Bool {
        p.x > box.x && p.x < box.x + box.w && p.y > box.y && p.y < box.y + box.d
    }

    /// True when `box` stands between the eye and a point: the eye looks along (1, 1, 1).
    private func hides(_ box: SceneBox, _ p: ScenePoint) -> Bool {
        let near = max(box.x - p.x, box.y - p.y, box.z - p.z, 0)
        let far = min(box.x + box.w - p.x, box.y + box.d - p.y, box.z + box.h - p.z)
        return far > near + 1e-9
    }

    // MARK: Links

    @Test(arguments: Variant.allCases)
    func everyLinkRunsFromCentreToCentre(variant: Variant) {
        let plan = ScenePlan(variant), ends = targets(variant)
        #expect(plan.links.count == ends.count)
        for (link, end) in zip(plan.links, ends) {
            #expect(plan.boxes.contains(ScenePlan.source) && plan.boxes.contains(end), "both parts are drawn")
            #expect(link.points.first == ScenePlan.source.centre)
            #expect(link.points.last == end.centre, "ends at \(String(describing: link.points.last)), the part's centre is \(end.centre)")
        }
    }

    @Test(arguments: Variant.allCases)
    func everyLinkLiesOnTheGroundAlongTheAxesWithOneBendAtMost(variant: Variant) {
        for link in ScenePlan(variant).links {
            #expect(link.points.count == 2 || link.points.count == 3)
            #expect(link.points.allSatisfy { $0.z == ScenePlan.slab.z + ScenePlan.slab.h })
            for (a, b) in zip(link.points, link.points.dropFirst()) {
                #expect((a.x == b.x) != (a.y == b.y), "one ground axis at a time: \(a) to \(b)")
                let p = a.projected, q = b.projected
                let slope = Double(abs(q.y - p.y) / abs(q.x - p.x))
                #expect(abs(slope - 1 / 3.0.squareRoot()) < 1e-9, "30 degrees on screen: \(slope)")
            }
        }
    }

    @Test(arguments: Variant.allCases)
    func noLinkRunsUnderAThirdPartOrAnotherLinksStop(variant: Variant) {
        let plan = ScenePlan(variant)
        for (link, end) in zip(plan.links, targets(variant)) {
            // The beam is over the opening, not on the ground.
            for box in plan.boxes where box != ScenePlan.source && box != end && box.z == ScenePlan.floor {
                #expect(!samples(link).contains { covers(box, $0) }, "the link runs through \(box)")
            }
        }
    }

    /// At least four dashes show between the parts, so the eye sees a link and not a stray mark.
    @Test(arguments: Variant.allCases)
    func fourDashesOfEveryLinkShow(variant: Variant) {
        let plan = ScenePlan(variant)
        for link in plan.links {
            let seen = Double(samples(link).filter { p in !plan.boxes.contains { hides($0, p) } }.count) * 0.1
            #expect(seen >= 4 * link.period, "\(seen) units show, a dash and its gap are \(link.period)")
        }
    }

    /// A link that goes through shows on the far side of the gate too.
    @Test(arguments: [Variant.allowed, .mixed])
    func theAllowedLinkComesOutOfTheGate(variant: Variant) throws {
        let plan = ScenePlan(variant)
        let gateEnd = ScenePlan.nearPost.x + ScenePlan.nearPost.w
        let out = samples(try #require(plan.links.first)).filter { p in p.x > gateEnd && !plan.boxes.contains { hides($0, p) } }
        #expect(Double(out.count) * 0.1 >= plan.links[0].period, "\(out.count) samples show past the gate")
    }

    /// A whole dash begins where the link leaves its first part, and the one run ends on the picture it began with.
    @Test(arguments: Variant.allCases)
    func theDashesStartAtThePartsEdgeBeforeAndAfterTheRun(variant: Variant) {
        for link in ScenePlan(variant).links {
            let hidden = Double(samples(link).filter { covers(ScenePlan.source, $0) }.count) * 0.1
            #expect(abs(hidden - link.exit) < 0.2, "it leaves the part after \(hidden), not \(link.exit)")
            for run in [0.0, 1.0] {
                let atEdge = (link.phase(run: run) + link.exit).truncatingRemainder(dividingBy: link.period)
                #expect(abs(atEdge) < 1e-9 || abs(atEdge - link.period) < 1e-9, "run \(run): \(atEdge) into a dash at the edge")
            }
            #expect(link.phase(run: 1) >= 0, "a stroke takes no negative phase")
            #expect(link.phase(run: 0.5) < link.phase(run: 0), "the dashes move away from the source")
        }
    }

    // MARK: Parts and frame

    @Test(arguments: Variant.allCases)
    func everyPartStandsOnTheSlab(variant: Variant) {
        let slab = ScenePlan.slab
        for box in ScenePlan(variant).boxes {
            #expect(box.x >= slab.x && box.x + box.w <= slab.x + slab.w, "\(box)")
            #expect(box.y >= slab.y && box.y + box.d <= slab.y + slab.d, "\(box)")
            #expect(box.z == slab.z + slab.h || box.z == ScenePlan.nearPost.z + ScenePlan.nearPost.h, "it floats: \(box)")
        }
    }

    /// No two parts run into each other.
    @Test(arguments: Variant.allCases)
    func noTwoPartsOverlap(variant: Variant) {
        let boxes = ScenePlan(variant).boxes
        for i in boxes.indices {
            for j in boxes.indices where j > i {
                let (a, b) = (boxes[i], boxes[j])
                let apart = a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.d <= b.y || b.y + b.d <= a.y || a.z + a.h <= b.z || b.z + b.h <= a.z
                #expect(apart, "\(a) and \(b)")
            }
        }
    }

    /// Painted back to front: a later part is never wholly behind an earlier one.
    @Test(arguments: Variant.allCases)
    func thePartsArePaintedBackToFront(variant: Variant) {
        let boxes = ScenePlan(variant).boxes
        for i in boxes.indices {
            for j in boxes.indices where j > i {
                let (first, later) = (boxes[i], boxes[j])
                let behind = later.x + later.w <= first.x || later.y + later.d <= first.y || later.z + later.h <= first.z
                let ahead = later.x >= first.x + first.w || later.y >= first.y + first.d || later.z >= first.z + first.h
                #expect(ahead || !behind, "\(later) is painted over \(first), which stands in front of it")
            }
        }
    }

    /// Everything drawn stays inside the view with half of its line, at a small and a large size and mirrored.
    @Test(arguments: [60.0, 128, 220], [false, true])
    func everythingStaysInsideTheView(width: Double, mirrored: Bool) {
        let frame = ScenePlan.frame
        let size = CGSize(width: width, height: width * Double(frame.height / frame.width))
        let projection = SceneProjection(size: size, mirrored: mirrored)
        let half = CGFloat(projection.line(ScenePlan.edgeLine) / 2)
        let room = CGRect(origin: .zero, size: size).insetBy(dx: half - 0.01, dy: half - 0.01)
        for variant in Variant.allCases {
            let plan = ScenePlan(variant)
            for p in ([plan.ground] + plan.boxes).flatMap(\.corners).map(projection.point) {
                #expect(room.contains(p), "\(variant) at \(width): \(p) outside \(room)")
            }
            if let lamp = plan.lamp {
                let top = projection.point(lamp).y - CGFloat(ScenePlan.lampRadius * projection.scale)
                #expect(top >= half - 0.01, "the lamp is cut at the top: \(top)")
            }
        }
    }

    /// Right to left the source is on the right: each point is the same distance from the other edge.
    @Test func rightToLeftMirrorsThePicture() {
        let size = CGSize(width: 220, height: 140)
        let left = SceneProjection(size: size, mirrored: false), right = SceneProjection(size: size, mirrored: true)
        let source = ScenePlan.source.centre, destination = ScenePlan.destination.centre
        #expect(left.point(source).x < left.point(destination).x)
        #expect(right.point(source).x > right.point(destination).x)
        #expect(abs(left.point(source).x + right.point(source).x - size.width) < 1e-9)
        #expect(left.point(source).y == right.point(source).y)
    }

    @Test func noTwoVariantsDrawTheSame() {
        let plans = Variant.allCases.map(ScenePlan.init)
        for i in plans.indices {
            for j in plans.indices where j > i {
                // Without the colours: the shape alone tells them apart.
                let same = plans[i].links.map(\.points) == plans[j].links.map(\.points) && plans[i].links.map(\.dash) == plans[j].links.map(\.dash)
                    && plans[i].boxes.map(\.corners) == plans[j].boxes.map(\.corners) && plans[i].lamp == plans[j].lamp
                #expect(!same, "\(Variant.allCases[i]) and \(Variant.allCases[j])")
            }
        }
    }

    // MARK: Motion and colour

    /// The run is `motion-progress`, which Reduce Motion turns into no animation at all.
    @Test func theRunIsStillUnderReduceMotion() {
        #expect(MotionToken.progress.animation(reduceMotion: true) == nil)
        #expect(!IsometricScene(.allowed).runsLinks, "nothing moves unless the app asks")
    }

    @Test func theAccentFacesAreTheTokensAndFollowAnotherAccent() {
        typealias T = GlamorTokens.Color
        let copper = AccentTheme.copper.illustration
        #expect(copper.top == T.illustrationAccentTop && copper.left == T.illustrationAccentLeft && copper.right == T.illustrationAccentRight)
        for hex in [("#3c4110", "#c3c88a"), ("#1d4ed8", "#93c5fd")] {
            let faces = AccentTheme(lightHex: hex.0, darkHex: hex.1)!.illustration
            #expect(faces.top != copper.top && faces.left != copper.left && faces.right != copper.right, "no copper in \(hex.0)")
            let steps = [faces.top, faces.left, faces.right].map { AccentTheme.luminance($0.light) }
            #expect(steps[0] > steps[1] && steps[1] > steps[2], "lit from above and the left: \(steps)")
            #expect(faces.top.light == faces.top.dark && faces.left.light == faces.left.dark && faces.right.light == faces.right.dark)
        }
    }

    /// The mixes are design-tokens' own: with the copper's light value they give its three tokens, within one step of 8 bits.
    @Test func theMixesGiveTheCopperTokens() {
        typealias T = GlamorTokens.Color
        let copper = T.accent.light
        for (mix, token) in [(AccentTheme.Mix(l: 0.809, k: 0.79, n: -1), T.illustrationAccentTop), (AccentTheme.Mix(l: 0.466, k: 0.85, n: 5), T.illustrationAccentRight)] {
            let made = AccentTheme.apply(mix, to: copper)
            for (a, b) in [(made.red, token.light.red), (made.green, token.light.green), (made.blue, token.light.blue)] {
                #expect(abs(a - b) <= 1.5 / 255, "\(made) against \(token.light)")
            }
        }
    }
}

#if os(macOS)
import AppKit

extension IsometricSceneTests {
    /// The links are 3:1 on the slab, and so is the ink on every plain face, in every mode.
    @Test func linksAndEdgesReadInEveryMode() {
        typealias C = GlamorTokens.Color
        for (dark, high) in ColorMeasure.allModes {
            for (name, link) in [("ok", C.success600), ("danger", C.danger600), ("warn", C.warning600), ("off", C.textMuted)] {
                let ratio = ConnectionPartsTests.ratio(link, on: C.surfaceSunken, dark: dark, high: high)
                #expect(ratio >= 3, "\(name) dark=\(dark) high=\(high) ratio=\(ratio)")
            }
            for face in [C.surfaceSunken, C.illustrationFaceTop, C.illustrationFaceLeft, C.illustrationFaceRight] {
                let ratio = ConnectionPartsTests.ratio(C.illustrationInk, on: face, dark: dark, high: high)
                #expect(ratio >= 3, "ink dark=\(dark) high=\(high) ratio=\(ratio)")
            }
        }
    }

    @Test func itTakesItsWidthAndStopsAtItsWidest() {
        func size(_ width: CGFloat) -> CGSize {
            NSHostingController(rootView: IsometricScene(.allowed)).sizeThatFits(in: CGSize(width: width, height: 1000))
        }
        let ratio = ScenePlan.frame.height / ScenePlan.frame.width
        for (given, drawn) in [(96.0, 96.0), (128, 128), (220, 220), (900, 220)] as [(CGFloat, CGFloat)] {
            let s = size(given)
            #expect(abs(s.width - drawn) <= 1 && abs(s.height - drawn * ratio) <= 1, "given \(given): \(s)")
        }
    }

    @Test func voiceOverSkipsItUnlessTheAppNamesIt() async {
        let silent = HostedScene(VStack { IsometricScene(.denied); Text(verbatim: "Words") }, size: CGSize(width: 240, height: 200))
        await silent.settle()
        #expect(silent.node(named: "Words") != nil, "the tree:\n\(silent.dump())")
        #expect(!silent.nodes().contains { $0.role == NSAccessibility.Role.image.rawValue }, "the tree:\n\(silent.dump())")

        let named = HostedScene(IsometricScene(.denied, label: "One connection is blocked"), size: CGSize(width: 240, height: 160))
        await named.settle()
        let pictures = named.nodes().filter { $0.name == "One connection is blocked" }
        #expect(pictures.count == 1 && pictures.first?.role == NSAccessibility.Role.image.rawValue, "the tree:\n\(named.dump())")
    }

    private final class Sight: WindowSight {
        var seen = false
        override func isSeen(_ window: NSWindow) -> Bool { seen }
    }

    /// The links wait for a window that can be seen, and run once however often it is covered after that.
    @Test func theLinksRunOnceAndOnlyWhenTheWindowIsSeen() async {
        let sight = Sight()
        var runs = 0
        var scene = IsometricScene(.allowed, runsLinks: true)
        scene.onRun = { runs += 1 }
        let hosted = HostedScene(scene.environment(\.windowSight, sight), size: CGSize(width: 240, height: 160))
        await hosted.settle()
        #expect(runs == 0, "nobody can see the window")
        for seen in [true, false, true] {
            sight.seen = seen
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: hosted.window)
            await hosted.settle()
        }
        #expect(runs == 1)
    }
}
#endif
