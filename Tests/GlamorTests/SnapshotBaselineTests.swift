import CoreGraphics
import Foundation
import Testing

/// The comparison itself, on drawn images, so it runs on every system with a plain `swift test`: it needs no scene
/// and no baseline.
struct SnapshotBaselineTests {
    /// A white image with a black block of `block` by `block` pixels, and every pixel of the rest moved by `noise` steps.
    private func image(width: Int = 100, height: Int = 100, block: Int = 0, noise: Int = 0) -> SnapshotBaseline.Pixels {
        var bytes = [UInt8](repeating: 255, count: width * height * 4)
        for pixel in 0..<(width * height) {
            let inBlock = pixel % width < block && pixel / width < block
            for channel in 0..<3 { bytes[pixel * 4 + channel] = inBlock ? 0 : UInt8(255 - noise) }
        }
        return SnapshotBaseline.Pixels(width: width, height: height, bytes: bytes)
    }

    @Test func identicalImagesDifferInNothing() {
        let result = SnapshotBaseline.difference(image(block: 10), image(block: 10))
        #expect(result == .init(differing: 0, total: 10_000, worst: 0, sizeChanged: false))
        #expect(result.passes())
    }

    @Test func noiseWithinTheChannelToleranceIsNotADifference() {
        let result = SnapshotBaseline.difference(image(noise: SnapshotBaseline.channelTolerance), image())
        #expect(result.differing == 0)
        #expect(result.worst == SnapshotBaseline.channelTolerance)
        #expect(result.passes())
    }

    @Test func noiseOneStepOverTheToleranceIsADifferenceOnEveryPixel() {
        let result = SnapshotBaseline.difference(image(noise: SnapshotBaseline.channelTolerance + 1), image())
        #expect(result.differing == result.total)
        #expect(!result.passes())
    }

    @Test func aDifferingShareAtTheLimitPassesAndOneMorePixelFails() {
        // 100 by 100 = 10,000 pixels; the limit of 0.2% is 20 pixels. A 4 by 5 block would be 20, so take a row.
        var bytes = image().bytes
        for pixel in 0..<20 { for channel in 0..<3 { bytes[pixel * 4 + channel] = 0 } }
        var rendered = SnapshotBaseline.Pixels(width: 100, height: 100, bytes: bytes)
        #expect(SnapshotBaseline.difference(rendered, image()).passes())
        for channel in 0..<3 { rendered.bytes[20 * 4 + channel] = 0 }
        let result = SnapshotBaseline.difference(rendered, image())
        #expect(result.differing == 21)
        #expect(!result.passes())
    }

    @Test func aMovedBlockFails() {
        #expect(!SnapshotBaseline.difference(image(block: 10), image(block: 0)).passes())
    }

    @Test func aChangedSizeFailsWhateverTheShare() {
        let result = SnapshotBaseline.difference(image(width: 100, height: 100), image(width: 101, height: 100))
        #expect(result.sizeChanged)
        #expect(!result.passes(share: 1))
    }

    @Test func aPngWrittenAndReadBackGivesTheSamePixels() throws {
        let original = image(block: 30)
        let data = try #require(SnapshotBaseline.png(original))
        #expect(try SnapshotBaseline.pixels(of: data) == original)
    }

    /// Against another commit's pictures: the other folder's picture when it has one, never the stored one in its place, and a scene
    /// with no picture anywhere is missing.
    @Test func aSceneIsComparedWithTheOtherFolderWhenOneIsGiven() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("glamor-reference-\(UUID().uuidString)", isDirectory: true)
        let stored = root.appendingPathComponent("stored", isDirectory: true), other = root.appendingPathComponent("other", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for folder in [stored, other] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        for (folder, name) in [(stored, "both"), (other, "both"), (stored, "new")] {
            try Data().write(to: folder.appendingPathComponent("\(name).png"))
        }
        typealias Reference = SnapshotBaseline.Reference
        #expect(SnapshotBaseline.reference(named: "both", other: nil, stored: stored) == Reference.picture(stored.appendingPathComponent("both.png")))
        #expect(SnapshotBaseline.reference(named: "both", other: other, stored: stored) == Reference.picture(other.appendingPathComponent("both.png")))
        #expect(SnapshotBaseline.reference(named: "new", other: other, stored: stored) == Reference.changedOnPurpose)
        #expect(SnapshotBaseline.reference(named: "none", other: other, stored: stored) == Reference.missing)
        #expect(SnapshotBaseline.reference(named: "none", other: nil, stored: stored) == Reference.missing)
    }

    @Test func dataThatIsNotAPngIsRefused() {
        #expect(throws: SnapshotBaseline.Failure.self) { try SnapshotBaseline.pixels(of: Data("not a png".utf8)) }
    }
}
