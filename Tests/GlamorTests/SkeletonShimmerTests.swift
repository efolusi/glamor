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
    private func rgba(_ view: some View, scheme: ColorScheme, direction: LayoutDirection = .leftToRight) throws
        -> (pixels: [UInt8], width: Int, height: Int) {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, scheme).environment(\.layoutDirection, direction))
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

    private func frame(_ motion: SkeletonMotion, _ phase: Double, scheme: ColorScheme,
                       direction: LayoutDirection = .leftToRight) throws -> [Int] {
        // The middle row, one RGBA sum per column: red + green + blue + alpha.
        let image = try rgba(SkeletonFace(motion: motion, phase: phase, width: size.width, height: size.height), scheme: scheme,
                             direction: direction)
        let row = image.height / 2
        return (0..<image.width).map { x in (0..<4).map { Int(image.pixels[(row * image.width + x) * 4 + $0]) }.reduce(0, +) }
    }

    /// The band travels in the reading direction, as a progress indicator does (Apple HIG, Right to left: flip controls that
    /// show progress): left to right in English, right to left in Arabic or Hebrew.
    @Test(arguments: [ColorScheme.light, .dark], [LayoutDirection.leftToRight, .rightToLeft])
    func theBandIsVisibleOverTheBarAndTravelsInTheReadingDirection(scheme: ColorScheme, direction: LayoutDirection) throws {
        let rest = try frame(.sweep, 0, scheme: scheme, direction: direction)
        #expect(try frame(.sweep, 1, scheme: scheme, direction: direction) == rest, "the loop starts and ends on the plain bar")
        func brightest(_ phase: Double) throws -> (column: Int, by: Int) {
            let now = try frame(.sweep, phase, scheme: scheme, direction: direction)
            let diffs = zip(now, rest).map { abs($0 - $1) }
            let top = diffs.max()!
            return (diffs.firstIndex(of: top)!, top)
        }
        let early = try brightest(0.3), late = try brightest(0.7)
        #expect(early.by >= 6 && late.by >= 6, "the band shows over subtle: \(early.by), \(late.by) (RGBA sum of a column)")
        let travel = direction == .leftToRight ? late.column - early.column : early.column - late.column
        #expect(travel > rest.count / 4, "\(direction): the band went from column \(early.column) to \(late.column) of \(rest.count)")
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

    // MARK: Waiting in a parallel run
    //
    // In a parallel `swift test` the other suites hold the main actor for seconds at a time: a 20 ms sleep in this suite came back
    // after 4.4 s and after 5.35 s. A wait bounded by wall time then closes before the view under test has had a single frame.
    // So the waits below count turns of the main actor, and the DelayedLoading tests judge each run by the time the view saw.

    /// Gives the main actor up to `turns` turns (a 20 ms sleep, then layout and drawing of `host`), stopping early when `done`
    /// holds. Each turn lasts 20 ms or more, so 50 turns are at least a second.
    private func wait(turns: Int, _ host: NSView, until done: () -> Bool = { false }) async {
        var left = turns
        while left > 0, !done() {
            left -= 1
            try? await Task.sleep(for: .milliseconds(20))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
    }

    // MARK: Inside DelayedLoading

    @MainActor private final class Seen {
        var appeared = 0
        var disappeared = 0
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
            DelayedLoading(isBusy: busy) {
                Skeleton(width: 80).onAppear { seen.appeared += 1 }.onDisappear { seen.disappeared += 1 }
            }
            .frame(width: 120, height: 40)
            .onAppear { seen.started = .now; setBusy { busy = $0 } }
        }

        /// The update that hands DelayedLoading `isBusy: false`: from here its wait is cancelled.
        private func noteEnd() { if !busy, seen.ended == nil { seen.ended = .now } }
    }

    /// Hosts a skeleton in DelayedLoading, ends the work `busyFor` after the harness appears, lets the hold pass, and says
    /// how often the skeleton appeared and left and how long the view was busy.
    private func appearances(busyFor: Duration) async -> (count: Int, gone: Int, busy: Duration?) {
        let seen = Seen()
        var setBusy: ((Bool) -> Void)?
        let host = NSHostingView(rootView: Harness(seen: seen) { setBusy = $0 })
        let window = hiddenWindow(host, size: CGSize(width: 120, height: 40))
        await wait(turns: 250, host) { setBusy != nil }
        try? await Task.sleep(for: busyFor)
        setBusy?(false)
        await wait(turns: 250, host) { seen.ended != nil }
        // A skeleton that showed stays at least hold-spinner (500 ms) and then leaves; one that did not show has 50 turns
        // (a second or more) to show by mistake.
        await wait(turns: 250, host) { seen.disappeared > 0 }
        await wait(turns: 50, host)
        // Read before the window goes: taking the view out of it makes the skeleton disappear too.
        let result = (seen.appeared, seen.disappeared, seen.busy)
        window.contentView = nil
        return result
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

    @Test func aLongLoadShowsTheSkeletonOnceAndHidesItAfterTheWork() async throws {
        let run = await appearances(busyFor: .milliseconds(700))
        let busy = try #require(run.busy)
        #expect(busy >= LoadingTiming.delay)
        #expect(run.count == 1, "busy \(busy): the skeleton appeared \(run.count) times")
        #expect(run.gone == 1, "the work ended, so the skeleton left after the hold: it left \(run.gone) times")
    }

    // MARK: It moves while it can be seen, and costs nothing when it cannot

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

    @Test func theLoopClockTicksWhileItRunsAndStopsWhenItsViewLeaves() async {
        let ticks = Ticks()
        let host = NSHostingView(rootView: AnyView(Ticking(ticks: ticks, paused: false)))
        let window = hiddenWindow(host, size: CGSize(width: 200, height: 40))
        await wait(turns: 250, host) { ticks.count >= 10 }
        #expect(ticks.count >= 10, "a running loop keeps giving new dates: \(ticks.count) in 250 turns of the main actor")
        host.rootView = AnyView(EmptyView())
        await wait(turns: 5, host)
        let gone = ticks.count
        await wait(turns: 25, host)
        #expect(ticks.count == gone, "the view left, so its clock stopped: \(gone) then \(ticks.count)")
        window.contentView = nil
    }

    @Test func aPausedLoopClockDoesNotTick() async {
        let ticks = Ticks()
        let host = NSHostingView(rootView: Ticking(ticks: ticks, paused: true))
        let window = hiddenWindow(host, size: CGSize(width: 200, height: 40))
        await wait(turns: 10, host)
        let first = ticks.count
        await wait(turns: 25, host)
        #expect(ticks.count == first, "paused: one frame, then nothing: \(first) then \(ticks.count)")
        window.contentView = nil
    }

    /// The window's own drawing of the view, RGBA bytes, and its pixels per point.
    private func shot(_ host: NSView) throws -> [UInt8] {
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        let data = try #require(rep.bitmapData)
        return Array(UnsafeBufferPointer(start: data, count: rep.bytesPerRow * rep.pixelsHigh))
    }

    /// Waits until the drawing of `host` differs from `before`, for up to `turns` turns. True when it changed.
    private func changes(_ host: NSView, from before: [UInt8], turns: Int = 250) async -> Bool {
        var changed = false
        await wait(turns: turns, host) {
            changed = ((try? shot(host)) ?? before) != before
            return changed
        }
        return changed
    }

    /// Says whether a window can be seen, as the test sets it, so a test decides what the skeleton's window watcher reads.
    private final class TestSight: WindowSight {
        var seen: Bool
        init(seen: Bool) { self.seen = seen }
        override func isSeen(_ window: NSWindow) -> Bool { seen }
    }

    /// Mounts `view` in a hidden window with `sight` as the window watcher's source.
    private func mount(_ view: some View, sight: WindowSight) -> (host: NSHostingView<AnyView>, window: NSWindow) {
        let host = NSHostingView(rootView: AnyView(view.padding(4).environment(\.windowSight, sight)))
        return (host, hiddenWindow(host, size: CGSize(width: 128, height: 24)))
    }

    /// Tells the skeleton's watcher that the window's occlusion changed, as AppKit does when a window is shown, covered or minimised.
    private func occlusionChanged(_ window: NSWindow) {
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
    }

    @Test func aSkeletonInAWindowThatCanBeSeenSweeps() async throws {
        let (host, window) = mount(Skeleton(width: 120, height: 16), sight: TestSight(seen: true))
        await wait(turns: 10, host)
        let before = try shot(host)
        #expect(Set(before).count > 2, "the bar is drawn")
        #expect(await changes(host, from: before), "seen, so the band moves")
        window.contentView = nil
    }

    @Test func aSkeletonPausesWhileItsWindowCannotBeSeenAndGoesOnWhenItCanAgain() async throws {
        let sight = TestSight(seen: false)
        let (host, window) = mount(Skeleton(width: 120, height: 16), sight: sight)
        await wait(turns: 10, host)
        let hidden = try shot(host)
        #expect(!(await changes(host, from: hidden, turns: 30)), "not seen, so it does not move")

        sight.seen = true
        occlusionChanged(window)
        #expect(await changes(host, from: hidden), "seen again, so it moves again")

        sight.seen = false
        occlusionChanged(window)
        await wait(turns: 5, host)
        let paused = try shot(host)
        #expect(!(await changes(host, from: paused, turns: 30)), "not seen any more, so it stops again")
        window.contentView = nil
    }

    /// The Reduce Motion loop, mounted: the bar changes as a whole, column by column the same, and no band travels.
    @Test func underReduceMotionAMountedSkeletonPulsesInPlace() async throws {
        let (host, window) = mount(SkeletonLoop(motion: .pulse, width: 120, height: 16), sight: TestSight(seen: true))
        await wait(turns: 10, host)
        let before = try shot(host)
        var after = before
        await wait(turns: 250, host) {
            after = (try? shot(host)) ?? before
            return Self.difference(before, after) >= 3
        }
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        let scale = rep.pixelsWide / Int(host.bounds.width), row = rep.pixelsHigh / 2
        func level(_ pixels: [UInt8], _ x: Int) -> Int { (0..<3).map { Int(pixels[row * rep.bytesPerRow + x * 4 + $0]) }.reduce(0, +) }
        // Inside the bar, away from its rounded ends (the bar runs from 4 to 124 pt).
        let columns = (10 * scale)..<(118 * scale)
        let changes = columns.map { level(after, $0) - level(before, $0) }
        #expect(changes.allSatisfy { $0 != 0 }, "the pulse changed every column of the bar")
        #expect(changes.max()! - changes.min()! <= 4, "one level for the whole bar, so nothing travels: \(changes.min()!) to \(changes.max()!)")
        window.contentView = nil
    }

    /// The largest change of a colour channel between two drawings.
    private static func difference(_ a: [UInt8], _ b: [UInt8]) -> Int {
        zip(a, b).map { abs(Int($0) - Int($1)) }.max() ?? 0
    }

    /// With the system's own sight, a window that is never ordered on screen is not seen, so its skeleton does not move. Beside
    /// it, in a second such window, the same face on a clock that is not paused must move, so a run that drew nothing cannot pass.
    @Test func aSkeletonInAWindowThatIsNotOnScreenDoesNotMove() async throws {
        let size = CGSize(width: 128, height: 24)
        let host = NSHostingView(rootView: Skeleton(width: 120, height: 16).padding(4))
        let window = hiddenWindow(host, size: size)
        let control = NSHostingView(rootView: TimelineView(G.Motion.loopClock(paused: false)) { context in
            SkeletonFace(motion: .sweep, phase: SkeletonMotion.sweep.phase(at: context.date), width: 120, height: 16).padding(4)
        })
        let controlWindow = hiddenWindow(control, size: size)
        #expect(!window.occlusionState.contains(.visible), "the window is not on screen")
        await wait(turns: 10, host)
        let before = try shot(host)
        try #require(await changes(control, from: try shot(control)), "the clock that is not paused moved, so frames were drawn")
        await wait(turns: 10, host)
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
            .appendingPathComponent("Sources/Glamor")
        for name in ["macOS/Feedback.swift", "macOS/SkeletonShimmer.swift", "Shapes/SkeletonFace.swift", "iOS/Feedback+iOS.swift"] {
            let text = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
            #expect(!text.contains("repeatForever"), "\(name): a loop is written in Motion.swift only (scripts/check-motion.sh)")
            #expect(!text.contains("No shimmer"), "\(name): the decision of 2026-11-15 (no shimmer) is replaced")
        }
    }
}
#endif
