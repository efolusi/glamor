#if os(macOS)
import Glamor
import SwiftUI

/// The check list in a detail panel: three checks that passed, a group with its count, and two that need attention with a message
/// behind "Details for support". Its controls are those two buttons, so this scene's list in scripts/window/WindowCheck.swift
/// reads the rows with their status and opens the first message.
struct ChecksScene: View {
    /// The keys are data, not words: a check's own name reads the same in every language.
    static var items: [CheckItem] {
        [
            CheckItem(name: Words.text("checks.service"), status: .passed, key: "daemon"),
            CheckItem(name: Words.text("checks.rules"), status: .passed, key: "rules file"),
            CheckItem(name: Words.text("checks.names"), status: .passed, key: "name lookups"),
            CheckItem(name: Words.text("checks.sensor"), status: .needsAttention, key: "sensor: 16", detail: Words.text("checks.sensorCount")),
            CheckItem(name: Words.text("checks.permission"), status: .needsAttention, key: "sensor: permission",
                      detail: Words.text("checks.permissionWhat"), support: Words.text("checks.permissionSupport")),
            CheckItem(name: Words.text("checks.queue"), status: .needsAttention, key: "sensor: queue",
                      detail: Words.text("checks.queueWhat"), support: Words.text("checks.queueSupport")),
        ]
    }

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity)
            DetailPanel(title: Words.text("checks.title"), subtitle: Words.text("checks.subtitle")) { CheckList(Self.items) }
        }
        .frame(width: 400, height: 520)
        .background(G.panel)
        .background(EnvironmentProbe())
    }
}
#endif
