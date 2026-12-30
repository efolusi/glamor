#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// Pictures of the connection page's parts for a person to look at (no baseline): the sidebar with a place marked Soon,
/// the back link with its crumb, an explain box with a link, the decision chain allowed and denied, and the parent chain,
/// in light, dark and both with Increase contrast. Runs only with GLAMOR_REVIEW_SHOTS set to a folder.
@MainActor
struct ConnectionShotsTests {
    static let folder = ProcessInfo.processInfo.environment["GLAMOR_REVIEW_SHOTS"].map { URL(fileURLWithPath: $0) }

    struct Page: View {
        var body: some View {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: G.Space.s2) {
                    SidebarItem("Connections", symbol: "arrow.left.arrow.right", isSelected: false) {}
                    SidebarItem("Rules", symbol: "list.bullet", isSelected: false) {}
                    SidebarItem("Reports", symbol: "doc.text", isSelected: false, isSoon: true) {}
                    SidebarItem("Country", symbol: "globe", isSelected: true, isSoon: true) {}
                    Spacer(minLength: 0)
                }
                .padding(G.Space.s8)
                .frame(width: 200)
                .background(G.window)
                VStack(alignment: .leading, spacing: 0) {
                    BackLink("Connections", current: "Connection 12") {}
                        .padding(.horizontal, G.Space.s24)
                        .frame(maxWidth: .infinity, minHeight: G.Height.header - G.Line.hair, alignment: .leading)
                    Rectangle().fill(G.border).frame(height: G.Line.hair)
                    HStack(alignment: .top, spacing: G.Space.s20) {
                        VStack(alignment: .leading, spacing: G.Space.s20) {
                            ExplainBox(symbol: "arrow.left.arrow.right", title: "Address check, nothing sent",
                                       text: "Before connecting, your system tests each address of the server with a UDP socket to pick the best one. No data goes out.",
                                       link: "See the real connection") {}
                            ExplainBox(symbol: "questionmark.circle", title: "How sure is this name?",
                                       text: "The program asked for this name, and the answer pointed to this address.")
                            section("Why") {
                                DecisionChain(verdict: .allowed, steps: [
                                    DecisionStep(symbol: "list.bullet", title: "No rule for curl", detail: "Your rules do not name this program", role: .checked),
                                    DecisionStep(symbol: "shield", title: "Mode: Allow and log", detail: "Everything without a rule is allowed and logged", role: .decided),
                                ])
                            }
                            section("Why it was denied") {
                                DecisionChain(verdict: .denied, steps: [
                                    DecisionStep(symbol: "nosign", title: "Rule 1 matched", detail: "Deny wget to every website and address", key: "r-1", role: .decided),
                                    DecisionStep(symbol: "shield", title: "The mode was not needed: a rule decided first.", role: .skipped),
                                ])
                            }
                        }
                        section("Started by") {
                            ParentChain([.path("/home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker"), .path("/usr/bin/bash"), .notRecorded])
                        }
                        .frame(width: 220)
                    }
                    .padding(G.Space.s24)
                }
                .background(G.panel)
            }
            .frame(width: 800, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
        }

        func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
            VStack(alignment: .leading, spacing: G.Space.s12) {
                Text(verbatim: title).textStyle(.titleS).foregroundStyle(G.text).fixedSize(horizontal: false, vertical: true)
                content()
            }
            .padding(G.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(G.card, in: RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous).strokeBorder(G.border))
        }
    }

    @Test(.enabled(if: ConnectionShotsTests.folder != nil), arguments: ReviewShotsTests.modes)
    func page(mode: ReviewShotsTests.Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var data: Data?
        NSAppearance(named: mode.appearance)!.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: Page().environment(\.colorScheme, mode.dark ? .dark : .light))
            renderer.scale = 2
            if let tiff = renderer.nsImage?.tiffRepresentation {
                data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            }
        }
        try #require(data).write(to: folder.appendingPathComponent("mac-connection-\(mode.name).png"))
    }
}
#endif
