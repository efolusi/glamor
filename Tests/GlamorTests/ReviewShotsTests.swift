#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// Pictures of the app-adoption parts for a person to look at (no baseline, nothing compared): Switch and Checkbox on and off,
/// ProtectedMark, FormHeader with and without a subtitle, and a 10-row DataTable in a card, in light, dark and both with Increase
/// contrast. Runs only with GLAMOR_REVIEW_SHOTS set to a folder; CI sets it and uploads the folder as the `review-shots` artifact.
@MainActor
struct ReviewShotsTests {
    static let folder = ProcessInfo.processInfo.environment["GLAMOR_REVIEW_SHOTS"].map { URL(fileURLWithPath: $0) }

    struct Mode: Sendable, CustomTestStringConvertible {
        var name: String
        var appearance: NSAppearance.Name
        var dark: Bool
        var testDescription: String { name }
    }
    static let modes = [
        Mode(name: "light", appearance: .aqua, dark: false),
        Mode(name: "dark", appearance: .darkAqua, dark: true),
        Mode(name: "light-contrast", appearance: .accessibilityHighContrastAqua, dark: false),
        Mode(name: "dark-contrast", appearance: .accessibilityHighContrastDarkAqua, dark: true),
    ]

    struct Row: Identifiable {
        let id: Int
        let name: String
        let state: String
    }

    struct Parts: View {
        let rows = (1...10).map { Row(id: $0, name: "web-\($0)", state: $0 % 3 == 0 ? "Stopped" : "Running") }
        var body: some View {
            VStack(alignment: .leading, spacing: G.Space.s24) {
                FormHeader(symbol: "server.rack", tint: G.accentFg, title: "New host", subtitle: "Add a server to manage")
                FormHeader(symbol: "server.rack", tint: G.accentFg, title: "Edit web-1")
                HStack(spacing: G.Space.s24) {
                    HStack(spacing: G.Space.s8) { Switch(title: "Off", isOn: .constant(false)); Text(verbatim: "Off") }
                    HStack(spacing: G.Space.s8) { Switch(title: "On", isOn: .constant(true)); Text(verbatim: "On") }
                    Checkbox("Unchecked", isOn: .constant(false))
                    Checkbox("Checked", isOn: .constant(true))
                    HStack(spacing: G.Space.s8) { Text(verbatim: "prod-db"); ProtectedMark() }
                }
                DataTable(columns: [DataTableColumn(title: "Name"), DataTableColumn(title: "State", width: 120),
                                    DataTableColumn(title: "", width: ProtectedMark.slot + 2 * G.Space.s12, sortable: false)],
                          items: rows, selection: .constant(3), sort: .constant(DataTableSort(column: "Name"))) { row in
                    Text(verbatim: row.name)
                    HStack(spacing: G.Space.s8) { StatusDot(color: row.state == "Running" ? G.ok : G.danger); Text(verbatim: row.state) }
                    if row.id == 2 { ProtectedMark() } else { Text(verbatim: "") }
                }
                .frame(height: 360)
                .clipShape(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: G.Radius.r12, style: .continuous).strokeBorder(G.border))
            }
            .textStyle(.body)
            .foregroundStyle(G.text)
            .padding(G.Space.s24)
            .frame(width: 720, alignment: .topLeading)
            .background(G.panel)
        }
    }

    @Test(.enabled(if: ReviewShotsTests.folder != nil), arguments: ReviewShotsTests.modes)
    func parts(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var data: Data?
        NSAppearance(named: mode.appearance)!.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: Parts().environment(\.colorScheme, mode.dark ? .dark : .light))
            renderer.scale = 2
            if let tiff = renderer.nsImage?.tiffRepresentation {
                data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            }
        }
        try #require(data).write(to: folder.appendingPathComponent("mac-parts-\(mode.name).png"))
    }

    /// The detail panel as Zoyya fills it, beside a strip of window ground so the hairline shows: `mac-detail-panel-<mode>.png`.
    @Test(.enabled(if: ReviewShotsTests.folder != nil), arguments: ReviewShotsTests.modes)
    func detailPanel(mode: Mode) throws {
        let folder = try #require(Self.folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = HStack(spacing: 0) { G.panel.frame(width: 40); DetailPanelTests.Sample(still: true) }.background(G.window)
        var data: Data?
        NSAppearance(named: mode.appearance)!.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: content.environment(\.colorScheme, mode.dark ? .dark : .light))
            renderer.scale = 2
            if let tiff = renderer.nsImage?.tiffRepresentation {
                data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            }
        }
        try #require(data).write(to: folder.appendingPathComponent("mac-detail-panel-\(mode.name).png"))
    }
}
#endif
