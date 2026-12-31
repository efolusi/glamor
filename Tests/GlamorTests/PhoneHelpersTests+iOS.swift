#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// The phone's own helpers: how long things move and wait, the loading list's row, the failure line's words and the smallest
/// main action on glass.
@MainActor
struct PhoneHelpersTestsIOS {
    // MARK: PhoneMotion

    @Test func withReduceMotionAMoveBecomesTheFastFadeAndNothingTravels() {
        #expect(PhoneMotion.seconds(.fast, reduceMotion: false) == 0.12)
        #expect(PhoneMotion.seconds(.base, reduceMotion: false) == 0.2)
        #expect(PhoneMotion.seconds(.fast, reduceMotion: true) == 0.12)
        #expect(PhoneMotion.seconds(.base, reduceMotion: true) == 0.12)
        #expect(PhoneMotion.travels(.base, reduceMotion: false))
        #expect(!PhoneMotion.travels(.base, reduceMotion: true))
        #expect(!PhoneMotion.travels(.fast, reduceMotion: false), "a fade never travels")
        #expect(G.Motion.animation(.base, reduceMotion: false) == G.Motion.base)
        #expect(G.Motion.animation(.base, reduceMotion: true) == G.Motion.fast)
    }

    @Test func aSpinnerStaysForTheRestOfItsHoldAndNoLonger() {
        #expect(PhoneMotion.loadingDelay == .milliseconds(300))
        #expect(PhoneMotion.holdLeft(shownFor: .zero) == .milliseconds(500))
        #expect(PhoneMotion.holdLeft(shownFor: .milliseconds(20)) == .milliseconds(480))
        #expect(PhoneMotion.holdLeft(shownFor: .milliseconds(500)) == .zero)
        #expect(PhoneMotion.holdLeft(shownFor: .seconds(2)) == .zero, "never a negative wait")
    }

    // MARK: ListSkeleton

    /// The alpha of every pixel of one frame of the row, on no ground, and the sum of its colour channels.
    private func frame(_ motion: SkeletonMotion, _ phase: Double) throws -> (alpha: [Int], colour: [Int]) {
        let renderer = ImageRenderer(content: ListSkeletonRow(motion: motion, phase: phase))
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
        let starts = stride(from: 0, to: pixels.count, by: 4)
        return (starts.map { Int(pixels[$0 + 3]) }, starts.map { Int(pixels[$0]) + Int(pixels[$0 + 1]) + Int(pixels[$0 + 2]) })
    }

    @Test func aLoadingRowSweepsAsTheMacsSkeletonDoes() throws {
        #expect(SkeletonMotion.resolved(reduceMotion: false) == .sweep)
        #expect(SkeletonMotion.sweep.cycle == .seconds(1.6))
        let rest = try frame(.sweep, 0), middle = try frame(.sweep, 0.5)
        #expect(rest.alpha.contains(255), "the row draws its shapes")
        #expect(rest.colour != middle.colour, "the band is over the shapes half way through the loop")
        // Where the row is empty at rest it stays empty. A few pixels on the round corners go from 0 to a trace, because the band is
        // drawn over an antialiased edge; a band that leaves its shape would put far more than that beside it.
        let outside = zip(rest.alpha, middle.alpha).filter { $0.0 == 0 }.map { $0.1 }
        let most = outside.max() ?? 0
        #expect(!outside.isEmpty && most <= 8, "the band stays inside the shapes: alpha \(most) of 255 beside them")
        #expect(try frame(.sweep, 1).colour == rest.colour, "the loop has no seam")
    }

    @Test func underReduceMotionALoadingRowPulsesInPlace() throws {
        #expect(SkeletonMotion.resolved(reduceMotion: true) == .pulse)
        let high = try frame(.pulse, 0), low = try frame(.pulse, 0.5)
        let solid = high.alpha.indices.filter { high.alpha[$0] == 255 }
        try #require(!solid.isEmpty)
        let levels = solid.map { low.alpha[$0] }
        #expect(levels.allSatisfy { (125...130).contains($0) }, "every shape goes to half at once, so nothing travels: \(levels.min()!) to \(levels.max()!)")
    }

    @MainActor private final class Frames {
        var motions: [SkeletonMotion] = []
        var phases = Set<Double>()
    }

    /// The list itself, mounted: after its 300 ms the rows draw frame after frame, with the motion the setting asks for. With no
    /// override it follows the system's setting. At most 250 turns of 20 ms, so a clock that never ticks fails and does not hang.
    @Test(arguments: [nil, false, true] as [Bool?]) func aMountedListMovesByTheReduceMotionSetting(reduces: Bool?) async {
        let frames = Frames()
        var list = ListSkeleton(text: "Reading the hosts…")
        list.reducesMotion = reduces
        list.onFrame = { motion, phase in frames.motions.append(motion); frames.phases.insert(phase) }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: list)
        window.isHidden = false
        window.layoutIfNeeded()
        #expect(frames.motions.isEmpty, "nothing shows before the delay")
        for _ in 0..<250 where frames.phases.count < 3 {
            try? await Task.sleep(for: .milliseconds(20))
            window.layoutIfNeeded()
        }
        window.isHidden = true
        window.rootViewController = nil
        let expected: SkeletonMotion = (reduces ?? UIAccessibility.isReduceMotionEnabled) ? .pulse : .sweep
        #expect(frames.phases.count >= 3, "the loop runs: \(frames.phases.count) frames")
        #expect(frames.motions.allSatisfy { $0 == expected }, "\(frames.motions.first.map { "\($0)" } ?? "none")")
    }

    @Test func aLoadingRowGrowsWithDynamicType() {
        func height(_ size: DynamicTypeSize) -> CGFloat {
            UIHostingController(rootView: ListSkeletonRow(motion: .still, phase: 0).environment(\.dynamicTypeSize, size))
                .sizeThatFits(in: CGSize(width: 358, height: CGFloat.infinity)).height
        }
        #expect(height(.accessibility5) > height(.large) * 1.5)
    }

    // MARK: FailureLine

    @Test func aFailureLineIsReadAsItsWordsWithoutTheServersControlCharacters() async throws {
        let controller = UIHostingController(rootView: FailureLine(text: "Not saved\u{1B}[31m: the server said no"))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 200))
        window.rootViewController = controller
        window.isHidden = false
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(50))
            window.layoutIfNeeded()
        }
        let view = try #require(controller.view)
        var elements = (view.accessibilityElements ?? []).compactMap { $0 as? NSObject }
        let count = view.accessibilityElementCount()
        if elements.isEmpty, count != NSNotFound, count > 0 {
            elements = (0..<count).compactMap { view.accessibilityElement(at: $0) as? NSObject }
        }
        #expect(elements.map { $0.accessibilityLabel ?? "" } == ["Not saved: the server said no"], "the words once, and no name for the icon")
    }

    // MARK: The main action on glass

    @Test(.enabled(if: GlassPath.systemHasGlass)) func aOneLetterMainActionIsStillATouchTarget() {
        guard #available(iOS 26, *) else { return }
        func size(_ title: String) -> CGSize {
            UIHostingController(rootView: Button(title) {}.buttonStyle(GlassMainActionStyle())).sizeThatFits(in: CGSize(width: 390, height: 200))
        }
        #expect(size("I").width >= 44, "\(size("I"))")
        #expect(size("I").height >= 44, "\(size("I"))")
        #expect(size("Deploy the whole site").width > size("I").width, "a longer label still sets the width")
    }
}
#endif
