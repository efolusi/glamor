import CoreGraphics
import Foundation
import ImageIO
import Testing

/// Stores and compares the snapshot baselines: PNGs of the gallery scenes in Tests/GlamorTests/Baselines.
///
/// A snapshot test (SnapshotTests, SnapshotTests+iOS) renders a scene, then hands the PNG to `check`:
///   GLAMOR_SNAPSHOT_RECORD=1   writes the PNG into Baselines (regenerate: scripts/check-snapshots.sh --record)
///   GLAMOR_SNAPSHOT_COMPARE=1  compares the PNG with the stored baseline (scripts/check-snapshots.sh)
///   GLAMOR_SNAPSHOT_BASELINES=path  with COMPARE: compare with the PNGs in that folder, another commit's scenes rendered on this
///                              machine (scripts/check-snapshots.sh --against), instead of the stored baselines
///   GLAMOR_SNAPSHOT_DIR=path   also writes the PNG there, for a person to look at; on a failed comparison it holds the
///                              rendered PNG and a diff PNG too (default for a failure: .build/snapshot-failures)
/// With none of them set the snapshot tests are skipped, so a plain `swift test` renders nothing. CI renders them with `--against`.
///
/// The threshold, two numbers, both measured and explained in Tests/GlamorTests/Baselines/README.md:
///   `channelTolerance`  a pixel counts as different when any of its red, green, blue or alpha values is more than this many
///                       steps (of 255) from the baseline's. Two renders on one Mac differ by 1 step at most (measured), so 8
///                       steps (3%) is eight times that noise; a changed token colour, a moved edge or a missing ring
///                       moves a pixel by far more.
///   `differingShare`    the comparison fails when more than this share of the pixels differ. 0.2% is some 260 pixels of a
///                       390 by 339 point scene: a moved row, a lost ring or a changed block of colour fails it, a text edge
///                       that shifts by a pixel after an OS update does not.
enum SnapshotBaseline {
    static let channelTolerance = 8
    static let differingShare = 0.002

    static let environment = ProcessInfo.processInfo.environment
    static var recording: Bool { environment["GLAMOR_SNAPSHOT_RECORD"] == "1" }
    static var comparing: Bool { environment["GLAMOR_SNAPSHOT_COMPARE"] == "1" }
    static var folderToLookAt: URL? { environment["GLAMOR_SNAPSHOT_DIR"].map { URL(fileURLWithPath: $0) } }
    /// True when a snapshot test has anything to do.
    static var wanted: Bool { recording || comparing || folderToLookAt != nil }

    /// Tests/GlamorTests/Baselines, found from this file's own path.
    static let baselines = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Baselines", isDirectory: true)

    /// What a rendered scene is compared with.
    enum Reference: Equatable {
        case picture(URL)
        /// The other folder has no such picture and the baselines do: the scene is new, or its baseline changed on purpose.
        case changedOnPurpose
        case missing
    }

    static func reference(named name: String, other: URL? = environment["GLAMOR_SNAPSHOT_BASELINES"].map { URL(fileURLWithPath: $0) },
                          stored: URL = baselines) -> Reference {
        let isThere = { (folder: URL) in FileManager.default.fileExists(atPath: folder.appendingPathComponent("\(name).png").path) }
        if let other, isThere(other) { return .picture(other.appendingPathComponent("\(name).png")) }
        guard isThere(stored) else { return .missing }
        return other == nil ? .picture(stored.appendingPathComponent("\(name).png")) : .changedOnPurpose
    }

    struct Difference: Equatable {
        /// Pixels with a channel more than `channelTolerance` away from the baseline's.
        var differing: Int
        var total: Int
        /// The largest channel step found, 0 to 255.
        var worst: Int
        /// A different image size is always a difference.
        var sizeChanged: Bool

        var share: Double { total == 0 ? 0 : Double(differing) / Double(total) }
        func passes(share limit: Double = SnapshotBaseline.differingShare) -> Bool { !sizeChanged && share <= limit }
    }

    struct Pixels: Equatable {
        var width: Int
        var height: Int
        var bytes: [UInt8]
    }

    enum Failure: Error, CustomStringConvertible {
        case notAnImage
        var description: String { "the data is not a PNG that ImageIO can read" }
    }

    /// The pixels of a PNG as 8 bit RGBA in sRGB, premultiplied: the same form for both images being compared.
    static func pixels(of png: Data) throws -> Pixels {
        guard let source = CGImageSourceCreateWithData(png as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw Failure.notAnImage }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw Failure.notAnImage }
        return Pixels(width: width, height: height, bytes: bytes)
    }

    static func difference(_ rendered: Pixels, _ baseline: Pixels, tolerance: Int = channelTolerance) -> Difference {
        guard rendered.width == baseline.width, rendered.height == baseline.height else {
            return Difference(differing: max(rendered.width * rendered.height, baseline.width * baseline.height),
                              total: max(rendered.width * rendered.height, baseline.width * baseline.height),
                              worst: 255, sizeChanged: true)
        }
        var differing = 0, worst = 0
        for pixel in 0..<(rendered.width * rendered.height) {
            var largest = 0
            for channel in 0..<4 {
                largest = max(largest, abs(Int(rendered.bytes[pixel * 4 + channel]) - Int(baseline.bytes[pixel * 4 + channel])))
            }
            worst = max(worst, largest)
            if largest > tolerance { differing += 1 }
        }
        return Difference(differing: differing, total: rendered.width * rendered.height, worst: worst, sizeChanged: false)
    }

    /// A PNG that is black where the two images agree within the tolerance and red where they do not.
    static func diffImage(_ rendered: Pixels, _ baseline: Pixels) -> Data? {
        guard rendered.width == baseline.width, rendered.height == baseline.height else { return nil }
        var bytes = [UInt8](repeating: 255, count: rendered.bytes.count)
        for pixel in 0..<(rendered.width * rendered.height) {
            var largest = 0
            for channel in 0..<4 {
                largest = max(largest, abs(Int(rendered.bytes[pixel * 4 + channel]) - Int(baseline.bytes[pixel * 4 + channel])))
            }
            let different = largest > channelTolerance
            bytes[pixel * 4] = different ? 255 : 0
            bytes[pixel * 4 + 1] = 0
            bytes[pixel * 4 + 2] = 0
        }
        return png(Pixels(width: rendered.width, height: rendered.height, bytes: bytes))
    }

    static func png(_ pixels: Pixels) -> Data? {
        var bytes = pixels.bytes
        let image: CGImage? = bytes.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: pixels.width, height: pixels.height, bitsPerComponent: 8,
                                          bytesPerRow: pixels.width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            return context.makeImage()
        }
        guard let image else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    /// Where a failed comparison leaves its rendered and diff PNGs.
    static var failureFolder: URL {
        folderToLookAt ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/snapshot-failures", isDirectory: true)
    }

    /// What a snapshot test does with one rendered PNG: write it for a person, record it, compare it, in that order.
    static func check(_ rendered: Data, named name: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let fileManager = FileManager.default
        if let folder = folderToLookAt {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            try rendered.write(to: folder.appendingPathComponent("\(name).png"))
        }
        let stored = baselines.appendingPathComponent("\(name).png")
        if recording {
            try fileManager.createDirectory(at: baselines, withIntermediateDirectories: true)
            try rendered.write(to: stored)
            return
        }
        guard comparing else { return }
        let baseline: Data
        switch reference(named: name) {
        case .picture(let url): baseline = try Data(contentsOf: url)
        case .changedOnPurpose:
            print("snapshot \(name): not compared, its stored baseline is new or changed in this commit")
            return
        case .missing:
            Issue.record("no baseline for \(name): record it with scripts/check-snapshots.sh --record", sourceLocation: sourceLocation)
            return
        }
        let new = try pixels(of: rendered), old = try pixels(of: baseline)
        let result = difference(new, old)
        guard !result.passes() else {
            print("snapshot \(name): \(result.differing) of \(result.total) pixels differ, largest step \(result.worst) of 255")
            return
        }
        try fileManager.createDirectory(at: failureFolder, withIntermediateDirectories: true)
        try rendered.write(to: failureFolder.appendingPathComponent("\(name).png"))
        if let diff = diffImage(new, old) { try diff.write(to: failureFolder.appendingPathComponent("\(name)-diff.png")) }
        let reason = result.sizeChanged
            ? "the size changed: \(new.width)x\(new.height) pixels now, \(old.width)x\(old.height) in the baseline"
            : "\(result.differing) of \(result.total) pixels differ (\(String(format: "%.3f", result.share * 100))%, limit \(differingShare * 100)%), largest step \(result.worst) of 255"
        Issue.record("snapshot \(name): \(reason); the rendered image and a diff are in \(failureFolder.path)", sourceLocation: sourceLocation)
    }
}
