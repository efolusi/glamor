import Glamor
import SwiftUI

/// The window of the consumer: a `Sidebar` with a header, a section of rows and a footer, and a page with a primary and
/// a secondary button. Public API of Glamor only (see public-api.txt).
struct ConsumerView: View {
    @State private var width = G.Width.sidebar
    @State private var selected = "inbox"
    @State private var sent = 0

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(width: $width, onHide: {}) {
                Text(verbatim: "consumer").textStyle(.titleS).foregroundStyle(G.text)
            } content: {
                SidebarSection("Mail", id: "mail") {
                    row("Inbox", symbol: "tray", id: "inbox")
                    row("Sent", symbol: "paperplane", id: "sent")
                }
            } footer: {
                row("Settings", symbol: "gearshape", id: "settings")
            }
            VStack(alignment: .leading, spacing: G.Space.s12) {
                Text(verbatim: selected).textStyle(.titleS).foregroundStyle(G.text)
                Button("Send") { sent += 1 }.primaryButton(shortcut: "⌘↩")
                Button("Cancel") {}.secondaryButton()
                Text(verbatim: "sent: \(sent)").foregroundStyle(G.text)
            }
            .padding(G.Space.s24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(G.window)
        }
        .frame(minWidth: G.Width.windowMin, minHeight: G.Height.windowMin)
    }

    private func row(_ title: String, symbol: String, id: String) -> some View {
        SidebarItem(title, symbol: symbol, isSelected: selected == id) { selected = id }
    }
}
