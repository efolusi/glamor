#if os(macOS)
import AppKit
import SwiftUI

/// Every scene the gallery can show. A new scene is one file in this folder and one line in `all`.
enum GalleryScenes {
    static let components = GalleryScene(name: "components", size: CGSize(width: 460, height: 560)) {
        NSHostingView(rootView: ComponentsScene().accentTheme(Options.accent))
    }

    /// The Pro and Soon marks, then the protected mark, the checkbox and the destructive button.
    static let marks = GalleryScene(name: "marks", size: CGSize(width: 460, height: 340)) {
        NSHostingView(rootView: MarksScene().accentTheme(Options.accent))
    }

    /// The verdict pill in its row states.
    static let verdict = GalleryScene(name: "verdict", size: CGSize(width: 460, height: 260)) {
        NSHostingView(rootView: VerdictScene().accentTheme(Options.accent))
    }

    /// The fold chip on folded, open and plain rows.
    static let fold = GalleryScene(name: "fold", size: CGSize(width: 460, height: 340)) {
        NSHostingView(rootView: FoldScene().accentTheme(Options.accent))
    }

    /// The detail panel with fields, a code to copy and a divider.
    static let detail = GalleryScene(name: "detail", size: CGSize(width: 560, height: 420)) {
        NSHostingView(rootView: DetailScene().accentTheme(Options.accent))
    }

    /// The position readout over a table of 1,000 rows.
    static let readout = GalleryScene(name: "readout", size: CGSize(width: 460, height: 400)) {
        NSHostingView(rootView: ReadoutScene().accentTheme(Options.accent))
    }

    /// The parts of a connection page: back link, explain box, decision and parent chains, a place not built yet.
    static let connection = GalleryScene(name: "connection", size: CGSize(width: 760, height: 560)) {
        NSHostingView(rootView: ConnectionScene().accentTheme(Options.accent))
    }

    /// The live switch, live, paused and off, each in its section head.
    static let live = GalleryScene(name: "live", size: CGSize(width: 560, height: 280)) {
        NSHostingView(rootView: LiveScene().accentTheme(Options.accent))
    }

    /// The check list in a detail panel: passed, needing attention, with a message to open.
    static let checks = GalleryScene(name: "checks", size: CGSize(width: 400, height: 520)) {
        NSHostingView(rootView: ChecksScene().accentTheme(Options.accent))
    }

    /// The isometric scene in its six variants.
    static let isometric = GalleryScene(name: "isometric", size: CGSize(width: 640, height: 380)) {
        NSHostingView(rootView: IsometricDemoScene().accentTheme(Options.accent))
    }

    /// The four AppKit-drawn controls, held still for a picture.
    static let appKit = GalleryScene(name: "appkit", size: CGSize(width: 460, height: 150)) {
        NSHostingView(rootView: AppKitScene().accentTheme(Options.accent))
    }

    static let all = [components, sidebarA, sidebarB, profile, marks, verdict, fold, detail, readout, connection, live, checks, isometric, appKit]

    /// The scene a launch with no `--scene` shows.
    static let fallback = components

    static func named(_ name: String) -> GalleryScene? { all.first { $0.name == name } }
}
#endif
