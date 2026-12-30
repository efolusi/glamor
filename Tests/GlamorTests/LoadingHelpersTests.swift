#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The waits and the moves behind the loading parts: nothing for 300 ms, then at least 500 ms; what each motion token becomes with
/// Reduce Motion; and the divider's handle and the sizes it stores. `DelayedLoading` and `Skeleton` are in `SkeletonShimmerTests`.
@MainActor
struct LoadingHelpersTests {
    // MARK: Waits

    @Test func aSpinnerStaysForTheRestOfItsHoldAndNoLonger() {
        #expect(LoadingTiming.delay == .milliseconds(300))
        #expect(LoadingTiming.holdLeft(shownFor: .zero) == .milliseconds(500))
        #expect(LoadingTiming.holdLeft(shownFor: .milliseconds(20)) == .milliseconds(480))
        #expect(LoadingTiming.holdLeft(shownFor: .milliseconds(500)) == .zero)
        #expect(LoadingTiming.holdLeft(shownFor: .seconds(2)) == .zero, "never a negative wait")
    }

    @Test func aWaitShowsAfterTheDelayAndHidesAfterItsHold() {
        #expect(WaitHold.step(isBusy: true, shown: false, shownFor: .zero) == .show(after: .milliseconds(300)))
        #expect(WaitHold.step(isBusy: true, shown: true, shownFor: .seconds(1)) == nil, "already on screen")
        #expect(WaitHold.step(isBusy: false, shown: true, shownFor: .milliseconds(100)) == .hide(after: .milliseconds(400)))
        #expect(WaitHold.step(isBusy: false, shown: true, shownFor: .seconds(1)) == .hide(after: .zero))
        #expect(WaitHold.step(isBusy: false, shown: false, shownFor: .zero) == nil, "fast work never showed one")
    }

    @Test func theGateKeepsTheBusyViewWhileItsSpinnerHolds() {
        let start = ContinuousClock.now
        var gate = SpinnerGate()
        #expect(!gate.spinnerShown)
        #expect(gate.showsBusy(true) && !gate.showsBusy(false))
        #expect(gate.wait(busy: true, now: start) == .milliseconds(300))
        #expect(gate.wait(busy: false, now: start) == nil, "nothing to hide")

        gate.settle(busy: true, now: start)
        #expect(gate.spinnerShown)
        #expect(gate.showsBusy(false), "the work ended, the spinner still holds")
        #expect(gate.wait(busy: true, now: start.advanced(by: .seconds(1))) == nil)
        #expect(gate.wait(busy: false, now: start.advanced(by: .milliseconds(20))) == .milliseconds(480))

        gate.settle(busy: false, now: start.advanced(by: .milliseconds(500)))
        #expect(!gate.spinnerShown && !gate.showsBusy(false))
    }

    private struct Load: View {
        @State var busy = true
        var body: some View {
            VStack {
                HeldLoading(isBusy: busy) { shown in Text(verbatim: shown ? "spinner" : "waiting") } done: { Text(verbatim: "3 hosts") }
                Button("Finish") { busy = false }
            }
        }
    }

    /// Up to 250 turns of the main actor (see `SkeletonShimmerTests`, "Waiting in a parallel run"), until a node has this name.
    private func appears<V: View>(_ name: String, in scene: HostedScene<V>) async -> Bool {
        for _ in 0..<250 {
            if scene.node(named: name) != nil { return true }
            try? await Task.sleep(for: .milliseconds(20))
            scene.host.layoutSubtreeIfNeeded()
            scene.host.displayIfNeeded()
        }
        return false
    }

    /// Mounted: the spinner comes no sooner than 300 ms after the start and, when the work ends as soon as it is seen, the result
    /// comes no sooner than 500 ms after that. Only lower bounds, so a slow runner cannot fail it.
    @Test func aHeldLoadShowsItsSpinnerLateAndItsResultAfterTheHold() async throws {
        let start = ContinuousClock.now
        let scene = HostedScene(Load(), size: CGSize(width: 300, height: 120))
        try #require(await appears("spinner", in: scene), "the tree:\n\(scene.dump())")
        #expect(start.duration(to: .now) >= .milliseconds(300))
        #expect(scene.node(named: "3 hosts") == nil, "the result waits:\n\(scene.dump())")
        #expect(scene.press(try #require(scene.node(named: "Finish", role: .button))))
        try #require(await appears("3 hosts", in: scene), "the tree:\n\(scene.dump())")
        #expect(start.duration(to: .now) >= .milliseconds(800))
        #expect(scene.node(named: "spinner") == nil)
    }

    @Test func aReadingLineSaysWhatItReadsOnceAndThenShowsTheResult() async throws {
        let busy = HostedScene(ReadingLine("Reading the hosts…", while: true) { Text(verbatim: "3 hosts") }, size: CGSize(width: 300, height: 120))
        try #require(await appears("Reading the hosts…", in: busy), "the tree:\n\(busy.dump())")
        #expect(busy.nodes().filter { $0.name == "Reading the hosts…" }.count == 1, "the tree:\n\(busy.dump())")
        #expect(!busy.nodes().contains { ["AXBusyIndicator", "AXProgressIndicator"].contains($0.role) }, "the spinner is not a second stop:\n\(busy.dump())")
        #expect(busy.node(named: "3 hosts") == nil)

        let done = HostedScene(ReadingLine("Reading the hosts…", while: false) { Text(verbatim: "3 hosts") }, size: CGSize(width: 300, height: 120))
        await done.settle()
        #expect(done.node(named: "3 hosts") != nil, "the tree:\n\(done.dump())")
        #expect(done.node(named: "Reading the hosts…") == nil)
    }

    // MARK: RunSymbol

    @Test func theLastResultStaysUntilTheSpinnerShows() {
        typealias Shown = RunSymbol.Shown
        #expect(Shown(running: false, last: nil, spinnerShown: false) == .blank)
        #expect(Shown(running: true, last: nil, spinnerShown: false) == .blank)
        #expect(Shown(running: true, last: true, spinnerShown: false) == .symbol(failed: true), "a fast check never blanks the slot")
        #expect(Shown(running: true, last: true, spinnerShown: true) == .spinner)
        #expect(Shown(running: false, last: false, spinnerShown: false) == .symbol(failed: false))
    }

    @Test(arguments: [(false, true, GlamorText.Key.failed), (false, false, GlamorText.Key.done), (true, false, GlamorText.Key.running)])
    func aRunSymbolSaysItsStateInWords(running: Bool, failed: Bool, word: GlamorText.Key) async {
        let scene = HostedScene(RunSymbol(running: running, failed: failed), size: CGSize(width: 60, height: 60))
        await scene.settle()
        #expect(scene.node(named: GlamorText.string(word)) != nil, "the tree:\n\(scene.dump())")
    }

    // MARK: Motion

    @Test func withReduceMotionEveryMoveIsTheFastFadeAndABarJumps() {
        #expect(MotionToken.fast.animation(reduceMotion: false) == G.Motion.fast)
        #expect(MotionToken.base.animation(reduceMotion: false) == G.Motion.base)
        #expect(MotionToken.slow.animation(reduceMotion: false) == G.Motion.slow)
        #expect(MotionToken.progress.animation(reduceMotion: false) == G.Motion.progress)
        for token in [MotionToken.fast, .base, .slow] { #expect(token.animation(reduceMotion: true) == G.Motion.fast, "\(token)") }
        #expect(MotionToken.progress.animation(reduceMotion: true) == nil)
    }

    /// `AnyTransition` cannot be compared, so its written form is: the same for every kind with Reduce Motion, the plain fade's.
    @Test func withReduceMotionEveryTransitionIsAFade() {
        func written(_ transition: AnyTransition) -> String { String(reflecting: transition) }
        let fade = written(.opacity)
        for kind in [MotionTransition.appear(from: .top), .appear(from: .bottom), .fade, .drawer] {
            #expect(written(kind.transition(reduceMotion: true)) == fade, "\(kind)")
        }
        for kind in [MotionTransition.appear(from: .top), .drawer] {
            #expect(written(kind.transition(reduceMotion: false)) != fade, "\(kind) travels without Reduce Motion")
        }
    }

    // MARK: SplitHandle

    /// How many pixels a handle draws in a 60 by 60 room.
    private func ink(_ state: SplitHandle.State, hairline: Bool, tip: String? = nil) throws -> Int {
        let renderer = ImageRenderer(content: SplitHandle(axis: .horizontal, state: state, hairline: hairline, tip: tip).frame(width: 60, height: 60))
        let image = try #require(renderer.cgImage)
        let rep = NSBitmapImageRep(cgImage: image)
        return (0..<rep.pixelsWide).reduce(0) { sum, x in
            sum + (0..<rep.pixelsHigh).filter { (rep.colorAt(x: x, y: $0)?.alphaComponent ?? 0) > 0 }.count
        }
    }

    @Test func theSidebarsEdgeShowsItsGripOnlyWhenItIsUsed() throws {
        #expect(try ink(.rest, hairline: false) == 0, "at rest the edge is bare")
        for state in [SplitHandle.State.hover, .dragging, .focused] {
            #expect(try ink(state, hairline: false) > 0, "\(state)")
        }
        #expect(try ink(.rest, hairline: true) > 0, "between panes the line and the grip always show")
        #expect(try ink(.focused, hairline: true) > ink(.rest, hairline: true), "focus adds a ring")
        #expect(try ink(.dragging, hairline: true, tip: "288") > ink(.dragging, hairline: true), "a drag shows the width")
    }

    // MARK: SizeStore

    private func withStore(_ body: (SizeStore) throws -> Void) throws {
        let suite = "glamor.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(SizeStore(defaults: defaults))
    }

    @Test func aWidthIsStoredAsItWasAndShownInsideTheRoom() throws {
        try withStore { store in
            #expect(store.saved("sidebar") == nil)
            #expect(store.load("sidebar", default: 257, in: 200...320) == 256, "nothing saved: the default, on the 4-pt scale")
            store.save(289, for: "sidebar")
            #expect(store.load("sidebar", default: 256, in: 200...320) == 288)
            #expect(store.load("sidebar", default: 256, in: 200...240) == 240, "a small window gives way")
            #expect(store.saved("sidebar") == 289, "and the width the person chose is kept for when the room grows")
            #expect(store.saved("agent") == nil, "each area has its own key")
            store.clear("sidebar")
            #expect(store.saved("sidebar") == nil)
        }
    }

    @Test func aTablesColumnsAreStoredByNameInsideTheirLimits() throws {
        try withStore { store in
            store.saveColumn("name", width: 200, in: "hosts")
            store.saveColumn("state", width: 30, in: "hosts")
            store.saveColumn("address", width: 900, in: "hosts")
            #expect(store.columns("hosts") == ["name": 200, "state": 64, "address": 640])
            #expect(store.columns("jobs").isEmpty, "another table keeps its own")
            store.saveColumn("name", width: nil, in: "hosts")
            #expect(store.columns("hosts") == ["state": 64, "address": 640], "a double-click puts one column back")
            store.saveColumn("state", width: nil, in: "hosts")
            store.saveColumn("address", width: nil, in: "hosts")
            #expect(store.defaults.object(forKey: "size.columns.hosts") == nil, "an empty table leaves nothing behind")
        }
    }
}
#endif
