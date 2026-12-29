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
}
#endif
