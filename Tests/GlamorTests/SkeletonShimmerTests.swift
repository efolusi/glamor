#if os(macOS)
import AppKit
@testable import Glamor
import SwiftUI
import Testing

/// GL90, GL95: the Skeleton shimmers (a band over `subtle` sweeping linearly); with Reduce Motion it pulses in place (a slow
/// opacity pulse: never still, nothing travels, decision MD122); inside DelayedLoading a fast load shows nothing.
///
/// The motion is a function of a phase from 0 to 1, so it is read without a clock: `SkeletonMotion` says what moves, `SkeletonFace`
/// draws one frame, and the frames are read as pixels.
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
        #expect(SkeletonMotion.sweep.cycle == G.Motion.skeletonPeriod)
        #expect(SkeletonMotion.pulse.cycle == G.Motion.skeletonPeriod * 2, "one period each way")
        #expect(G.Motion.skeletonPeriod == .milliseconds(1600), "as Meridian's skeleton, 1.6 s a turn")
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

    @MainActor private final class Seen { var appeared = 0 }

    private struct Harness: View {
        let seen: Seen
        let setBusy: (@escaping (Bool) -> Void) -> Void
        @State private var busy = true
        var body: some View {
            DelayedLoading(isBusy: busy) { Skeleton(width: 80).onAppear { seen.appeared += 1 } }
                .frame(width: 120, height: 40)
                .onAppear { setBusy { busy = $0 } }
        }
    }

    /// Hosts a skeleton in DelayedLoading, lets `busyFor` pass, ends the work, and says how often the skeleton appeared.
    private func appearances(busyFor: Duration) async -> Int {
        let seen = Seen()
        var setBusy: ((Bool) -> Void)?
        let view = NSHostingView(rootView: Harness(seen: seen) { setBusy = $0 })
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 120, height: 40), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.frame = CGRect(x: 0, y: 0, width: 120, height: 40)
        try? await Task.sleep(for: busyFor)
        setBusy?(false)
        try? await Task.sleep(for: .seconds(1))
        window.contentView = nil
        return seen.appeared
    }

    @Test func aFastLoadShowsNoSkeletonAndSoNoShimmer() async {
        #expect(await appearances(busyFor: .milliseconds(100)) == 0)
    }

    @Test func aLongLoadShowsTheSkeleton() async {
        #expect(await appearances(busyFor: .milliseconds(700)) == 1)
    }

    /// A loop is written in Motion.swift only, and the stale owner decision (2026-11-15, no shimmer) is gone from the skeleton's files.
    @Test func theSkeletonHasNoLoopOfItsOwnAndNoStaleDecision() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Glamor/macOS")
        for name in ["Feedback.swift", "SkeletonShimmer.swift"] {
            let text = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
            #expect(!text.contains("repeatForever"), "\(name): a loop is written in Motion.swift only (scripts/check-motion.sh)")
            #expect(!text.contains("No shimmer"), "\(name): the owner decision of 2026-11-15 is replaced (GL90)")
        }
    }
}
#endif
