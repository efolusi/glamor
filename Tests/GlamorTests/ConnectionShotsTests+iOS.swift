#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// Pictures of the connection page's parts at phone width (no baseline): the back link as the navigation bar's back, an
/// explain box with a link, the decision chain allowed and denied, the parent chain, and a place marked Soon, in light,
/// dark, and at the largest accessibility text size in both. Runs only with GLAMOR_REVIEW_SHOTS set.
@MainActor
struct ConnectionShotsTestsIOS {
    static let folder = ProcessInfo.processInfo.environment["GLAMOR_REVIEW_SHOTS"].map { URL(fileURLWithPath: $0) }
    /// Default and the largest accessibility text, light and dark.
    static let modes = [
        ReviewShotsTestsIOS.Mode(name: "light", dark: false, high: false, largest: false),
        ReviewShotsTestsIOS.Mode(name: "dark", dark: true, high: false, largest: false),
        ReviewShotsTestsIOS.Mode(name: "light-largest-text", dark: false, high: false, largest: true),
        ReviewShotsTestsIOS.Mode(name: "dark-largest-text", dark: true, high: false, largest: true),
    ]

    struct Page: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                BackLink("Connections", current: "Connection 12") {}
                    .padding(.horizontal, G.Space.s8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: G.Space.s12) {
                    Text(verbatim: "Connection 12").font(G.title).foregroundStyle(G.text)
                    ExplainBox(symbol: "arrow.left.arrow.right", title: "Address check, nothing sent",
                               text: "Before connecting, your system tests each address of the server with a UDP socket to pick the best one. No data goes out.",
                               link: "See the real connection") {}
                    section("Why it was denied") {
                        DecisionChain(verdict: .denied, steps: [
                            DecisionStep(symbol: "nosign", title: "Rule 1 matched", detail: "Deny wget to every website and address", key: "r-1", role: .decided),
                            DecisionStep(symbol: "shield", title: "The mode was not needed: a rule decided first.", role: .skipped),
                        ])
                    }
                    section("Why") {
                        DecisionChain(verdict: .allowed, steps: [
                            DecisionStep(symbol: "list.bullet", title: "No rule for curl", detail: "Your rules do not name this program", role: .checked),
                            DecisionStep(symbol: "shield", title: "Mode: Allow and log", role: .decided),
                        ])
                    }
                    section("Started by") {
                        ParentChain([.path("/home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker"), .path("/usr/bin/bash"), .notRecorded])
                    }
                    VStack(spacing: 0) {
                        SidebarItem("Rules", symbol: "list.bullet", isSelected: false) {}
                        SidebarItem("Reports", symbol: "doc.text", isSelected: false, isSoon: true) {}
                    }
                    .background(G.card, in: RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous))
                }
                .padding(G.Space.s16)
            }
            .frame(width: 390, alignment: .topLeading)
            .background(G.window)
        }

        func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
            VStack(alignment: .leading, spacing: G.Space.s12) {
                Text(verbatim: title).font(G.headline).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
                content()
            }
            .padding(G.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(G.card, in: RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous))
        }
    }

    @Test(.enabled(if: ConnectionShotsTestsIOS.folder != nil), arguments: ConnectionShotsTestsIOS.modes)
    func page(mode: ReviewShotsTestsIOS.Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = Page()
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
        try #require(png).write(to: folder.appendingPathComponent("ios-connection-\(mode.name).png"))
    }
}
#endif
