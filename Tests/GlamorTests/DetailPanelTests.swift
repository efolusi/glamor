#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import Glamor

/// The detail panel (inspector). Expected sizes come from the approved Zoyya first-screen design (`.insp` and `.kv`:
/// 340 wide, padding 20, gap 20, a label column of 84, column gap 12, row gap 10), not from this code.
@MainActor
struct DetailPanelTests {
    /// A real connection row from the approved design's data (zoyya v0.4.3 on a CI runner).
    static let hash = "1ccbd3dae948374ba8eef1ebda26c64b783ede50b463196e53666e0880bdac60"

    /// The panel as Zoyya fills it. Also the picture in ReviewShotsTests.
    struct Sample: View {
        /// True for a still picture (no scroll view).
        var still = false
        var body: some View {
            let panel = DetailPanel(title: "Connection 10", subtitle: "Today, 11:07") {
                DetailFields {
                    DetailField("Program", text: "/usr/bin/curl")
                    DetailField("Account", text: "1001")
                    DetailField("Started by", text: "bash < Runner.Worker < (earlier not recorded)")
                    DetailField("Address", text: "151.101.21.55 port 443, TCP")
                    DetailField("Host", spoken: "www.kernel.org (name from a DNS answer; Zoyya did not look it up again)") {
                        Text(verbatim: "www.kernel.org ") + Text(verbatim: "(name from a DNS answer; Zoyya did not look it up again)").foregroundStyle(G.text3)
                    }
                    DetailField("Verdict", spoken: VerdictPill.spoken(.allowed, caption: "no rule")) { VerdictPill(.allowed, caption: "no rule") }
                }
                DetailDivider()
                DetailFields {
                    DetailCopyField("SHA-256", value: DetailPanelTests.hash)
                    DetailField("Connections", text: "14, 11:02 to 11:07")
                }
                HStack(spacing: G.Space.s8) {
                    Button {} label: { Label { Text(verbatim: "Deny") } icon: { Image(systemName: "nosign") } }
                        .secondaryButton().frame(maxWidth: .infinity)
                    Button {} label: { Label { Text(verbatim: "Allow") } icon: { Image(systemName: "lock") } }
                        .secondaryButton().frame(maxWidth: .infinity)
                }
            }
            (still ? panel.still() : panel).frame(height: 620)
        }
    }

    @Test func sizesComeFromTheApprovedDesign() {
        #expect(DetailPanel<EmptyView>.width == 340)
        #expect(DetailPanel<EmptyView>.padding == 20)
        #expect(DetailPanel<EmptyView>.gap == 20)
        #expect(DetailPanel<EmptyView>.subtitleGap == 2)
        #expect(DetailField<Text>.labelWidth == 84)
        #expect(DetailField<Text>.columnGap == 12)
        #expect(DetailFields<EmptyView>.rowGap == 10)
    }

    @Test func theCopyButtonIsNamedByItsFieldInEnglishAndIndonesian() {
        #expect(DetailCopyField.copyName("SHA-256", language: "en") == "Copy SHA-256")
        #expect(DetailCopyField.copyName("SHA-256", language: "id") == "Salin SHA-256")
    }

    /// The muted label holds 4.5:1 on the panel in light, dark and both with Increase contrast.
    @Test func theLabelReadsOnThePanelInEveryMode() {
        typealias C = GlamorTokens.Color
        for (dark, high) in ColorMeasure.allModes {
            let value = VerdictPillTests.ratio(VerdictPillTests.pick(C.textMuted, dark: dark, high: high),
                                               VerdictPillTests.pick(C.surfacePanel, dark: dark, high: high))
            #expect(value >= 4.5, "dark=\(dark) high=\(high) ratio=\(value)")
        }
    }

    /// VoiceOver: the panel is a container named by its title; each field is one element "label, value"; the copy
    /// field reads its value whole and its button is named by the field.
    @Test func voiceOverReadsFieldsAsOneElementEach() async throws {
        let scene = HostedScene(Sample(), size: CGSize(width: 340, height: 620))
        await scene.settle()
        #expect(scene.node(named: "Connection 10") != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "Account, 1001") != nil, "the tree:\n\(scene.dump())")
        #expect(scene.node(named: "SHA-256, " + Self.hash) != nil, "the tree:\n\(scene.dump())")
        let copy = try #require(scene.node(named: DetailCopyField.copyName("SHA-256")), "the tree:\n\(scene.dump())")
        #expect(copy.frame.width >= G.Height.control24 - 1, "\(copy.frame)")
        #expect(scene.node(named: "1001") == nil, "the value must not be a second stop:\n\(scene.dump())")
    }

    /// The panel keeps its width whatever its parent offers.
    @Test func thePanelIs340WideInAWideWindow() {
        #expect(abs(NSHostingView(rootView: Sample()).fittingSize.width - 340) <= 1)
    }

    /// A long value wraps under itself in the value column; it never truncates.
    @Test func aLongValueWraps() {
        let short = NSHostingView(rootView: DetailField("Host", text: "a").frame(width: 300)).fittingSize.height
        let long = NSHostingView(rootView: DetailField("Host", text: String(repeating: "eu-central-1.vendor.test ", count: 6))
            .frame(width: 300)).fittingSize.height
        #expect(long >= short * 3, "short=\(short) long=\(long)")
    }
}
#endif
