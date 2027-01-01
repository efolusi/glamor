#if os(macOS)
import Glamor
import SwiftUI

/// The live switch in three section heads: live (the dot), paused (no dot, and the line under the title says why) and off. Its
/// controls are the three switches, so this scene's list in scripts/window/WindowCheck.swift reads their names and values and
/// the paused line, and turns the first one off.
struct LiveScene: View {
    @State private var live = true
    @State private var paused = true
    @State private var jobs = false

    /// A list of 1,000 rows scrolled to its middle.
    static let position = TablePosition(first: 511, last: 523, total: 1000)

    var body: some View {
        VStack(alignment: .leading, spacing: G.Space.s32) {
            head(Words.text("live.connections")) {
                quiet(Words.text("live.newest"))
            } control: {
                LiveSwitch(isOn: $live)
            }
            head(Words.text("live.log")) {
                LivePausedLine(position: Self.position)
            } control: {
                LiveSwitch(isOn: $paused, isPaused: true)
            }
            head(Words.text("live.jobsTitle")) {
                quiet(Words.text("live.off"))
            } control: {
                LiveSwitch(Words.text("live.jobs"), isOn: $jobs)
            }
        }
        .padding(G.Space.s24)
        .frame(width: 560, height: 280, alignment: .topLeading)
        .background(G.panel)
        .background(EnvironmentProbe())
    }

    private func quiet(_ words: String) -> some View {
        Text(words).textStyle(.caption).foregroundStyle(G.text2)
    }

    private func head<Line: View, Control: View>(_ title: String, @ViewBuilder line: () -> Line,
                                                 @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: G.Space.s12) {
            VStack(alignment: .leading, spacing: G.Space.s2) {
                Text(title).textStyle(.titleS).foregroundStyle(G.text).accessibilityAddTraits(.isHeader)
                line()
            }
            Spacer(minLength: G.Space.s12)
            control()
        }
    }
}
#endif
