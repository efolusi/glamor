import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The parent chain: the processes that started a program, nearest first, in a vertical list on a 2 point rail.
///
/// - Each process shows its file name strong, and under it the full path in mono, `text3`, wrapping in its column and
///   never cut: a runner's path is long, and its end is what tells two runners apart.
/// - A process the source did not record is "(earlier not recorded)" in `text3`, in the library's words.
/// - The rail is the border colour on the leading edge, 12 before the words; it is decoration, the list's order says
///   the order. Each process is one VoiceOver element, "bash, /usr/bin/bash". No control, no motion.
public struct ParentChain: View {
    public enum Entry: Hashable, Sendable {
        /// A process by its full path.
        case path(String)
        /// The source did not record the processes before this point.
        case notRecorded
    }

    public let entries: [Entry]

    /// The rail's width and colour.
    public static let railWidth = G.Line.strong
    static let rail = G.border
    /// Rail to words.
    public static let inset = G.Space.s12
    /// Between two processes: space-1.5 (6).
    public static let rowGap = CGFloat(GlamorTokens.Length.space15)
    /// The path's colour (and the unrecorded line's).
    static let pathInk = G.text3

    public init(_ entries: [Entry]) {
        self.entries = entries
    }

    /// The file name of a path: its last part, a trailing "/" ignored.
    static func name(of path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    /// The path as drawn: a zero-width space after each "/" and ".", so it wraps there and Text never hyphenates inside
    /// a name. VoiceOver reads the path as given (`spoken`).
    static func breakable(_ path: String) -> String {
        path.reduce(into: "") { out, c in
            out.append(c)
            if c == "/" || c == "." { out.append("\u{200B}") }
        }
    }

    /// What "Copy" puts on the pasteboard: the raw path, never the drawn one with its break points; nil for an
    /// unrecorded parent.
    static func copyText(_ entry: Entry) -> String? {
        if case .path(let path) = entry { path } else { nil }
    }

    /// Puts the raw path on the pasteboard.
    static func copy(_ path: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        #else
        UIPasteboard.general.string = path
        #endif
    }

    /// What VoiceOver reads for a process.
    static func spoken(_ entry: Entry, language: String? = nil) -> String {
        switch entry {
        case .path(let path): name(of: path) + ", " + path
        case .notRecorded: GlamorText.string(.parentNotRecorded, language: language)
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) {
            // By position: a row holds no state of its own, and the caller passes the whole list again.
            ForEach(Array(entries.enumerated()), id: \.offset) { row($0.element) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func row(_ entry: Entry) -> some View {
        content(entry)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, Self.inset)
            .overlay(alignment: .leading) { Rectangle().fill(Self.rail).frame(width: Self.railWidth) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.spoken(entry))
            .accessibilityAddTraits(.isStaticText)
            .modifier(CopyPath(path: Self.copyText(entry)))
    }

    /// "Copy" in the context menu and as a VoiceOver action, for a recorded path only. The drawn path is not
    /// selectable: its zero-width spaces would come along.
    private struct CopyPath: ViewModifier {
        let path: String?
        func body(content: Content) -> some View {
            if let path {
                content
                    .contextMenu { Button(GlamorText.string(.copy)) { ParentChain.copy(path) } }
                    .accessibilityAction(named: GlamorText.string(.copy)) { ParentChain.copy(path) }
            } else {
                content
            }
        }
    }

    @ViewBuilder private func content(_ entry: Entry) -> some View {
        switch entry {
        case .path(let path):
            VStack(alignment: .leading, spacing: G.Space.s2) {
                #if os(macOS)
                Text(Self.breakable(Self.name(of: path))).textStyle(.bodyStrong).foregroundStyle(G.text)
                Text(Self.breakable(path)).textStyle(.mono).foregroundStyle(Self.pathInk)
                #else
                Text(Self.breakable(Self.name(of: path))).font(G.bodyStrong).foregroundStyle(G.text)
                Text(Self.breakable(path)).font(G.monoSmall).foregroundStyle(Self.pathInk)
                #endif
            }
        case .notRecorded:
            #if os(macOS)
            Text(Self.spoken(entry)).textStyle(.body).foregroundStyle(Self.pathInk)
            #else
            Text(Self.spoken(entry)).font(G.body).foregroundStyle(Self.pathInk)
            #endif
        }
    }
}
