#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// The check list on iOS: the disclosure is a touch target, and the list grows with Dynamic Type inside a phone's width.
extension CheckListTests {
    private func size<V: View>(_ view: V, _ type: DynamicTypeSize = .large) -> CGSize {
        UIHostingController(rootView: view.environment(\.dynamicTypeSize, type)).sizeThatFits(in: CGSize(width: 358, height: CGFloat.infinity))
    }

    @Test func theDisclosureIsATouchTarget() {
        #expect(CheckList.disclosureMinHeight == G.touch)
        let plain = CheckItem(name: "Rules file", status: .needsAttention), more = CheckItem(name: "Rules file", status: .needsAttention, support: "Refused.")
        #expect(size(CheckList([more])).height - size(CheckList([plain])).height >= 44)
    }

    @Test func anOpenMessageTakesItsRoom() {
        #expect(size(CheckList(Self.items).opened()).height > size(CheckList(Self.items)).height + 20)
    }

    @Test func theListGrowsAndStaysInsideThePhone() {
        let large = size(CheckList(Self.items)), largest = size(CheckList(Self.items), .accessibility5)
        #expect(largest.height > large.height * 1.5, "\(large) \(largest)")
        #expect(largest.width <= 358.5, "\(largest)")
    }
}
#endif
