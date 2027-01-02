#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// Pictures of the iOS app-adoption parts for a person to look at (no baseline): FormHeader with and without a subtitle,
/// ProtectedMark, Switch and Checkbox on and off, in light, dark, both with Increase Contrast, and at the largest accessibility
/// text size. Runs only with GLAMOR_REVIEW_SHOTS set (on a simulator through TEST_RUNNER_GLAMOR_REVIEW_SHOTS).
@MainActor
struct ReviewShotsTestsIOS {
    static let folder = ProcessInfo.processInfo.environment["GLAMOR_REVIEW_SHOTS"].map { URL(fileURLWithPath: $0) }

    struct Mode: Sendable, CustomTestStringConvertible {
        var name: String
        var dark: Bool
        var high: Bool
        var largest: Bool
        var testDescription: String { name }
    }
    static let modes = [
        Mode(name: "light", dark: false, high: false, largest: false),
        Mode(name: "dark", dark: true, high: false, largest: false),
        Mode(name: "light-contrast", dark: false, high: true, largest: false),
        Mode(name: "dark-contrast", dark: true, high: true, largest: false),
        Mode(name: "light-largest-text", dark: false, high: false, largest: true),
    ]

    struct Parts: View {
        var body: some View {
            VStack(alignment: .leading, spacing: G.Space.s12) {
                FormHeader(symbol: "server.rack", tint: G.accentFg, title: "New host", subtitle: "Add a server to manage")
                FormHeader(symbol: "server.rack", tint: G.accentFg, title: "Edit web-1")
                HStack(spacing: G.Space.s8) { Text(verbatim: "prod-db").font(G.body).foregroundStyle(G.text); ProtectedMark() }
                HStack(spacing: G.Space.s12) { Switch(title: "Off", isOn: .constant(false)); Switch(title: "On", isOn: .constant(true)) }
                Checkbox("Unchecked", isOn: .constant(false))
                Checkbox("Checked", isOn: .constant(true))
            }
            .padding(G.Space.s12)
            .frame(width: 390, alignment: .topLeading)
            .background(G.card)
        }
    }

    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func parts(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = Parts()
            .environment(\.colorScheme, mode.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-parts-\(mode.name).png"))
    }

    /// The detail panel as the pushed page on an iPhone (390 by 844, read only): `ios-detail-panel-<mode>.png`.
    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func detailPanel(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = DetailPanelTestsIOS.Sample(still: true)
            .frame(width: 390, height: 844)
            .environment(\.colorScheme, mode.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-detail-panel-\(mode.name).png"))
    }

    /// Four frames of a loading list's row, still: the band a third and two thirds of the way over, then the Reduce Motion pulse
    /// at its highest and its lowest: `ios-list-skeleton-<mode>.png`.
    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func listSkeleton(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = VStack(alignment: .leading, spacing: G.Space.s16) {
            ListSkeletonRow(motion: .sweep, phase: 0.35)
            ListSkeletonRow(motion: .sweep, phase: 0.65)
            ListSkeletonRow(motion: .pulse, phase: 0)
            ListSkeletonRow(motion: .pulse, phase: 0.5)
        }
        .padding(G.Space.s16)
        .frame(width: 390, alignment: .topLeading)
        .background(G.card)
        .environment(\.colorScheme, mode.dark ? .dark : .light)
        .environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-list-skeleton-\(mode.name).png"))
    }

    /// The fold chip on connection rows, at phone width: folded, open with its rows below, and a large count.
    struct Folds: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                row("api.github.com:443", 8, ground: G.accentSubtle)
                row("updates.example.net:443", 2, open: true)
                row("updates.example.net:443", 1, inner: true)
                row("updates.example.net:443", 1, inner: true)
                row("telemetry.example.org:443", 1000)
            }
            .background(G.card)
            .frame(width: 390, alignment: .topLeading)
        }

        func row(_ server: String, _ count: Int, open: Bool = false, inner: Bool = false, ground: Color = G.card) -> some View {
            HStack(spacing: G.Space.s8) {
                Text(verbatim: server).font(G.body).foregroundStyle(inner ? G.text2 : G.text)
                FoldChip(count: count, isOpen: open)
                Spacer(minLength: 0)
            }
            .padding(.leading, inner ? G.Row.padding + G.Space.s12 : G.Row.padding).padding(.trailing, G.Row.padding)
            .frame(maxWidth: .infinity, minHeight: G.touch, alignment: .leading)
            .background(ground)
        }
    }

    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func folds(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = Folds()
            .environment(\.colorScheme, mode.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-fold-\(mode.name).png"))
    }

    /// The live switch in phone section heads: live with its dot, paused with its line, and off.
    struct Live: View {
        var body: some View {
            VStack(alignment: .leading, spacing: G.Space.s16) {
                LiveSwitch(isOn: .constant(true))
                VStack(alignment: .leading, spacing: G.Space.s2) {
                    LiveSwitch(isOn: .constant(true), isPaused: true)
                    LivePausedLine(position: TablePosition(first: 511, last: 523, total: 1000))
                }
                LiveSwitch(isOn: .constant(false))
            }
            .padding(G.Space.s16)
            .frame(width: 390, alignment: .topLeading)
            .background(G.window)
        }
    }

    /// `ios-live-<mode>.png`. Drawn from a window: ImageRenderer draws no system switch.
    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func live(mode: Mode) async throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let controller = UIHostingController(rootView: Live().environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large))
        controller.safeAreaRegions = []
        let size = controller.sizeThatFits(in: CGSize(width: 390, height: CGFloat.infinity))
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.overrideUserInterfaceStyle = mode.dark ? .dark : .light
        window.traitOverrides.accessibilityContrast = mode.high ? .high : .normal
        window.rootViewController = controller
        window.isHidden = false
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(50))
            window.layoutIfNeeded()
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            if !window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) { window.layer.render(in: context.cgContext) }
        }
        window.isHidden = true
        window.rootViewController = nil
        try #require(image.pngData()).write(to: folder.appendingPathComponent("ios-live-\(mode.name).png"))
    }

    /// The check list on a phone's page, one message open: `ios-checks-<mode>.png`.
    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func checks(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = CheckList(CheckListTests.items).opened()
            .padding(G.Space.s16)
            .frame(width: 390, alignment: .topLeading)
            .background(G.window)
            .environment(\.colorScheme, mode.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-checks-\(mode.name).png"))
    }

    /// The isometric scene on a phone's page: the six variants in two columns, one at its widest, one at 96 in another accent, and
    /// one right to left.
    struct Isometric: View {
        static let other = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!
        private let all = IsometricScene.Variant.allCases
        var body: some View {
            VStack(spacing: G.Space.s24) {
                ForEach([0, 2, 4], id: \.self) { first in
                    HStack(spacing: G.Space.s24) {
                        IsometricScene(all[first])
                        IsometricScene(all[first + 1])
                    }
                }
                IsometricScene(.mixed)
                HStack(spacing: G.Space.s24) {
                    IsometricScene(.mixed).frame(width: 96).accentTheme(Self.other)
                    IsometricScene(.mixed).frame(width: 96).environment(\.layoutDirection, .rightToLeft)
                }
            }
            .padding(G.Space.s16)
            .frame(width: 390)
            .background(G.window)
        }
    }

    /// `ios-isometric-<mode>.png`.
    @Test(.enabled(if: ReviewShotsTestsIOS.folder != nil), arguments: ReviewShotsTestsIOS.modes)
    func isometric(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = Isometric()
            .environment(\.colorScheme, mode.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, mode.largest ? .accessibility5 : .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let traits = UITraitCollection {
            $0.userInterfaceStyle = mode.dark ? .dark : .light
            $0.accessibilityContrast = mode.high ? .high : .normal
        }
        var png: Data?
        traits.performAsCurrent { png = renderer.uiImage?.pngData() }
        try #require(png).write(to: folder.appendingPathComponent("ios-isometric-\(mode.name).png"))
    }
}
#endif
