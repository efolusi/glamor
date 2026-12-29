#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// The detail panel on iOS: the pushed page. Sizes from the approved Zoyya first-screen design (phone: label above the
/// value, 16 from the edges, a Copy button of 44).
@MainActor
struct DetailPanelTestsIOS {
    static let hash = "1ccbd3dae948374ba8eef1ebda26c64b783ede50b463196e53666e0880bdac60"

    /// The page as Zoyya fills it (read only on the phone: no Deny or Allow). Also the picture in ReviewShotsTestsIOS.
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
                    DetailCopyField("SHA-256", value: DetailPanelTestsIOS.hash)
                    DetailField("Connections", text: "14, 11:02 to 11:07")
                }
            }
            still ? panel.still() : panel
        }
    }

    @Test func sizesComeFromTheApprovedDesign() {
        #expect(DetailPanel<EmptyView>.padding == 16)
        #expect(DetailPanel<EmptyView>.gap == 16)
        #expect(DetailField<Text>.stackGap == 2)
        #expect(DetailFields<EmptyView>.rowGap == 10)
        #expect(G.touch == 44)
    }

    @Test func theCopyButtonIsNamedByItsFieldInEnglishAndIndonesian() {
        #expect(DetailCopyField.copyName("SHA-256", language: "en") == "Copy SHA-256")
        #expect(DetailCopyField.copyName("SHA-256", language: "id") == "Salin SHA-256")
    }

    /// A long code wraps at any character and never gains a hyphen (seen in the first iPhone picture: "…1eb-").
    @Test func aCodeBreaksWithoutHyphens() {
        let shown = DetailCopyField.breakable("ab-c")
        #expect(shown.replacingOccurrences(of: "\u{200B}", with: "") == "ab-c")
        #expect(shown.count == 7)
    }

    /// The page grows with Dynamic Type: at the largest accessibility size it is taller than at the default.
    @Test func thePageGrowsWithDynamicType() {
        func height(_ size: DynamicTypeSize) -> CGFloat {
            let host = UIHostingController(rootView: DetailField("Started by", text: "bash < Runner.Worker < (earlier not recorded)")
                .environment(\.dynamicTypeSize, size))
            return host.sizeThatFits(in: CGSize(width: 358, height: CGFloat.infinity)).height
        }
        #expect(height(.accessibility5) > height(.large) * 1.5)
    }
}
#endif
