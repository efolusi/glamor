#if os(macOS)
import AppKit
@testable import Glamor
import SwiftUI
import Testing

/// The Skeleton shimmers (a band over `subtle` sweeping linearly); with Reduce Motion it pulses in place (an opacity pulse:
/// never still, nothing travels); inside DelayedLoading a fast load shows nothing; a skeleton nobody can see does not move.
///
/// The motion is a function of a phase from 0 to 1, so it is read without a clock: `SkeletonMotion` says what moves, `SkeletonFace`
/// draws one frame, and the frames are read as pixels. The windows below are never ordered on screen, so a run shows nothing.
@MainActor
struct SkeletonShimmerTests {
    // MARK: What moves

    @Test func withoutReduceMotionTheBandSweepsLinearlyAndNothingPulses() {
        let motion = SkeletonMotion.resolved(reduceMotion: false, motionOff: false)
        #expect(motion == .sweep)
        let centres = stride(from: 0.0, through: 1.0, by: 0.25).compactMap { motion.bandCentre(phase: $0) }
        #expect(centres.count == 5, "a sweep has a band at every phase")
        let steps = zip(centres, centres.dropFirst()).map { $1 - $0 }
        #expect(steps.allSatisfy { $0 > 0 }, "the band only goes one way: \(centres)")
        #expect(steps.allSatisfy { abs($0 - steps[0]) < 1e-9 }, "linear: equal steps for equal time: \(steps)")
        #expect(centres.first! < 0 && centres.last! > 1, "the loop starts and ends with the band outside the bar, so it has no seam")
        for phase in stride(from: 0.0, through: 1.0, by: 0.125) {
            #expect(motion.opacity(phase: phase) == 1, "a sweep does not pulse")
        }
    }

    @Test func withReduceMotionItPulsesInPlaceNeverStillAndNothingTravels() {
        let motion = SkeletonMotion.resolved(reduceMotion: true, motionOff: false)
        #expect(motion == .pulse)
        let phases = Array(stride(from: 0.0, through: 1.0, by: 0.05))
        #expect(phases.allSatisfy { motion.bandCentre(phase: $0) == nil }, "nothing travels")
        let opacities = phases.map { motion.opacity(phase: $0) }
        #expect(opacities.max()! - opacities.min()! >= 0.3, "not still: the pulse is a visible change, \(opacities.min()!) to \(opacities.max()!)")
        #expect(opacities.min()! >= 0.4, "the bar never fades out, it stays a placeholder: \(opacities.min()!)")
        #expect(opacities.max()! <= 1)
        #expect(abs(motion.opacity(phase: 0) - motion.opacity(phase: 1)) < 1e-9, "the pulse loops without a jump")
    }

    @Test func onlyDebugSnapshotsDrawItStill() {
        for reduce in [false, true] {
            let motion = SkeletonMotion.resolved(reduceMotion: reduce, motionOff: true)
            #expect(motion == .still)
            #expect(motion.bandCentre(phase: 0.5) == nil)
            #expect(motion.opacity(phase: 0.5) == 1)
        }
        #expect(SkeletonMotion.resolved(reduceMotion: false) == .sweep, "outside snapshots (KOMANDO_APP_SNAPSHOT unset) it moves")
    }

    @Test func theLoopTakesItsPeriodFromTheMotionToken() {
        #expect(GlamorTokens.Duration.durLoopSlow == 1.6, "dur.loop-slow in design-tokens docs/motion.md: 1600 ms")
        #expect(G.Motion.skeletonPeriod == .seconds(GlamorTokens.Duration.durLoopSlow), "the period is the token, not a literal")
        #expect(SkeletonMotion.sweep.cycle == G.Motion.skeletonPeriod, "one turn of the band")
        #expect(SkeletonMotion.pulse.cycle == G.Motion.skeletonPeriod,
                "design-tokens: under reduced motion a shimmer becomes an in-place pulse over dur.loop-slow, down and back")
    }

    @Test func theSkeletonWaitsTheSpinnerDelayToken() {
        #expect(GlamorTokens.Duration.holdSpinnerDelay == 0.3, "hold.spinner-delay in design-tokens docs/motion.md: 300 ms")
        #expect(G.Motion.spinnerDelay == .seconds(GlamorTokens.Duration.holdSpinnerDelay))
        #expect(LoadingTiming.delay == G.Motion.spinnerDelay, "DelayedLoading waits this long before it shows the skeleton")
    }

    // MARK: What is drawn

    private let size = CGSize(width: 120, height: 16)

    /// RGBA of a render, 2 pixels to the point, top left first.
    private func rgba(_ view: some View, scheme: ColorScheme) throws -> (pixels: [UInt8], width: Int, height: Int) {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, scheme))
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        try #require(drawn)
        return (pixels, width, height)
    }

    private func frame(_ motion: SkeletonMotion, _ phase: Double, scheme: ColorScheme) throws -> [Int] {
        // The middle row, one RGBA sum per column: red + green + blue + alpha.
        let image = try rgba(SkeletonFace(motion: motion, phase: phase, width: size.width, height: size.height), scheme: scheme)
        let row = image.height / 2
        return (0..<image.width).map { x in (0..<4).map { Int(image.pixels[(row * image.width + x) * 4 + $0]) }.reduce(0, +) }
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func theBandIsAVisibleLightingOfTheBarThatTravelsLeftToRight(scheme: ColorScheme) throws {
        let rest = try frame(.sweep, 0, scheme: scheme)
        #expect(try frame(.sweep, 1, scheme: scheme) == rest, "the loop starts and ends on the plain bar")
        func brightest(_ phase: Double) throws -> (column: Int, by: Int) {
            let now = try frame(.sweep, phase, scheme: scheme)
            let diffs = zip(now, rest).map { abs($0 - $1) }
            let top = diffs.max()!
            return (diffs.firstIndex(of: top)!, top)
        }
        let early = try brightest(0.3), late = try brightest(0.7)
        #expect(early.by >= 6 && late.by >= 6, "the band shows over subtle: \(early.by), \(late.by) (RGBA sum of a column)")
        #expect(late.column - early.column > rest.count / 4, "the band moved right: column \(early.column) to \(late.column) of \(rest.count)")
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func underReduceMotionTheWholeBarPulsesAndNoPartOfItMoves(scheme: ColorScheme) throws {
        let high = try frame(.pulse, 0, scheme: scheme)
        let low = try frame(.pulse, 0.5, scheme: scheme)
        #expect(high != low, "not still: the two ends of the pulse differ")
        // Away from the rounded ends, every column takes the same change: one level for the whole bar, no band.
        let inside = (rest: 12, last: high.count - 12)
        let drops = (inside.rest..<inside.last).map { high[$0] - low[$0] }
        #expect(drops.allSatisfy { $0 > 0 }, "the pulse dims every column")
        #expect(drops.max()! - drops.min()! <= 4, "the same change in every column, so nothing travels: \(drops.min()!) to \(drops.max()!)")
    }

    // MARK: Inside DelayedLoading
    //
    // These run beside suites that hold the main actor for long stretches (the mounted-window tests), so a wall-clock wait in
    // the test is not the time the view saw. Each run measures how long the view was busy, from the harness's first appearance
    // to the update that gave DelayedLoading `isBusy: false`, and is judged by that.

    @MainActor private final class Seen {
        var appeared = 0
        var started: ContinuousClock.Instant?
        var ended: ContinuousClock.Instant?
        var busy: Duration? { started.flatMap { s in ended.map { s.duration(to: $0) } } }
    }

    private struct Harness: View {
        let seen: Seen
        let setBusy: (@escaping (Bool) -> Void) -> Void
        @State private var busy = true
        var body: some View {
            let _ = noteEnd()
            DelayedLoading(isBusy: busy) { Skeleton(width: 80).onAppear { seen.appeared += 1 } }
                .frame(width: 120, height: 40)
                .onAppear { seen.started = .now; setBusy { busy = $0 } }
        }

        /// The update that hands DelayedLoading `isBusy: false`: from here its wait is cancelled.
        private func noteEnd() { if !busy, seen.ended == nil { seen.ended = .now } }
    }

    /// Passes time on the main actor, laying out and drawing `host`, until `done` holds or `limit` passes.
    private func wait(upTo limit: Duration, _ host: NSView, until done: () -> Bool) async {
        let clock = ContinuousClock(), end = clock.now + limit
        while !done(), clock.now < end {
            try? await Task.sleep(for: .milliseconds(20))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
    }

    /// Hosts a skeleton in DelayedLoading, ends the work `busyFor` after the harness appears, lets the hold pass, and says
    /// how often the skeleton appeared and how long the view was busy.
    private func appearances(busyFor: Duration) async -> (count: Int, busy: Duration?) {
        let seen = Seen()
        var setBusy: ((Bool) -> Void)?
        let host = NSHostingView(rootView: Harness(seen: seen) { setBusy = $0 })
        let window = hiddenWindow(host, size: CGSize(width: 120, height: 40))
        await wait(upTo: .seconds(5), host) { setBusy != nil }
        try? await Task.sleep(for: busyFor)
        setBusy?(false)
        await wait(upTo: .seconds(5), host) { seen.ended != nil }
        // A skeleton that showed stays at least hold-spinner (500 ms); give it that, and its appearance, time to land.
        await wait(upTo: .seconds(1), host) { false }
        window.contentView = nil
        return (seen.appeared, seen.busy)
    }

    @Test func aLoadShorterThanTheDelayShowsNoSkeletonAndSoNoShimmer() async {
        // A run where the main actor was held until the delay had passed did not test a short load: it is taken again.
        var samples: [Duration] = []
        for _ in 0..<5 {
            let run = await appearances(busyFor: .milliseconds(100))
            guard let busy = run.busy, busy < LoadingTiming.delay - .milliseconds(50) else {
                samples.append(run.busy ?? .zero)
                continue
            }
            #expect(run.count == 0, "busy \(busy), under the 300 ms delay, yet the skeleton appeared \(run.count) times")
            return
        }
        Issue.record("no run ended its load before the delay; the main actor was held each time: \(samples)")
    }

    @Test func aLongLoadShowsTheSkeletonOnce() async throws {
        let run = await appearances(busyFor: .milliseconds(700))
        let busy = try #require(run.busy)
        #expect(busy >= LoadingTiming.delay)
        #expect(run.count == 1, "busy \(busy): the skeleton appeared \(run.count) times")
    }

    // MARK: Nobody sees it, it costs nothing

    @MainActor private final class Ticks { var count = 0 }

    /// Counts how often the loop's clock gives its content a new date.
    private struct Ticking: View {
        let ticks: Ticks
        let paused: Bool
        var body: some View {
            TimelineView(G.Motion.loopClock(paused: paused)) { context in
                let _ = ticks.count += 1
                Text(verbatim: "\(context.date.timeIntervalSinceReferenceDate)")
            }
        }
    }

    /// A window that is never ordered on screen: nothing shows, and its occlusion state says it is not visible.
    private func hiddenWindow(_ host: NSView, size: CGSize) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
        return window
    }

    private func pass(_ time: Duration, _ host: NSView) async {
        let clock = ContinuousClock(), end = clock.now + time
        while clock.now < end {
            try? await Task.sleep(for: .milliseconds(50))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
    }

    @Test func theLoopClockTicksWhileItRunsAndStopsWhenItsViewLeaves() async {
        let ticks = Ticks()
        let host = NSHostingView(rootView: AnyView(Ticking(ticks: ticks, paused: false)))
        let window = hiddenWindow(host, size: CGSize(width: 200, height: 40))
        await wait(upTo: .seconds(5), host) { ticks.count >= 10 }
        #expect(ticks.count >= 10, "a running loop keeps giving new dates: \(ticks.count) in 5 s")
        host.rootView = AnyView(EmptyView())
        await pass(.milliseconds(100), host)
        let gone = ticks.count
        await pass(.milliseconds(500), host)
        #expect(ticks.count == gone, "the view left, so its clock stopped: \(gone) then \(ticks.count)")
        window.contentView = nil
    }

    @Test func aPausedLoopClockDoesNotTick() async {
        let ticks = Ticks()
        let host = NSHostingView(rootView: Ticking(ticks: ticks, paused: true))
        let window = hiddenWindow(host, size: CGSize(width: 200, height: 40))
        await pass(.milliseconds(200), host)
        let first = ticks.count
        await pass(.milliseconds(500), host)
        #expect(ticks.count == first, "paused: one frame, then nothing: \(first) then \(ticks.count)")
        window.contentView = nil
    }

    /// The window's own drawing of the view, RGBA bytes.
    private func shot(_ host: NSView) throws -> [UInt8] {
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        let data = try #require(rep.bitmapData)
        return Array(UnsafeBufferPointer(start: data, count: rep.bytesPerRow * rep.pixelsHigh))
    }

    /// The sweep and the Reduce Motion pulse read the same clock, so one of them shows that the clock pauses. Beside it, in a
    /// second window that is not on screen either, the same face on a clock that is not paused must move in the same time, so
    /// a run where nothing was drawn at all cannot pass.
    @Test func aSkeletonInAWindowThatIsNotOnScreenDoesNotMove() async throws {
        let size = CGSize(width: 128, height: 24)
        let host = NSHostingView(rootView: Skeleton(width: 120, height: 16).padding(4))
        let window = hiddenWindow(host, size: size)
        let control = NSHostingView(rootView: TimelineView(G.Motion.loopClock(paused: false)) { context in
            SkeletonFace(motion: .sweep, phase: SkeletonMotion.sweep.phase(at: context.date), width: 120, height: 16).padding(4)
        })
        let controlWindow = hiddenWindow(control, size: size)
        #expect(!window.occlusionState.contains(.visible), "the window is not on screen")
        await pass(.milliseconds(300), host)
        let before = try shot(host), controlBefore = try shot(control)
        let clock = ContinuousClock(), start = clock.now
        var controlMoved = false
        await wait(upTo: .seconds(5), control) {
            controlMoved = controlMoved || ((try? shot(control)) ?? controlBefore) != controlBefore
            return controlMoved && start.duration(to: clock.now) >= .milliseconds(400)
        }
        try #require(controlMoved, "the clock that is not paused moved in the same window kind, so frames were drawn")
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        let after = try shot(host)
        #expect(Set(before).count > 2, "the bar is drawn")
        let moved = zip(before, after).filter { $0 != $1 }.count
        #expect(moved == 0, "nobody sees it, so it does not move: \(moved) of \(before.count) bytes changed while the control moved")
        window.contentView = nil
        controlWindow.contentView = nil
    }

    /// A loop is written in Motion.swift only, and the stale decision of 2026-11-15 (no shimmer) is gone from the skeleton's files.
    @Test func theSkeletonHasNoLoopOfItsOwnAndNoStaleDecision() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Glamor/macOS")
        for name in ["Feedback.swift", "SkeletonShimmer.swift"] {
            let text = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
            #expect(!text.contains("repeatForever"), "\(name): a loop is written in Motion.swift only (scripts/check-motion.sh)")
            #expect(!text.contains("No shimmer"), "\(name): the decision of 2026-11-15 (no shimmer) is replaced")
        }
    }
}
#endif
