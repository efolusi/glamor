#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// The isometric scene on iOS: it takes the width of a phone's card, stops at its widest, and is a picture, so text size leaves it.
extension IsometricSceneTests {
    private func size(_ width: CGFloat, _ type: DynamicTypeSize = .large) -> CGSize {
        UIHostingController(rootView: IsometricScene(.warning).environment(\.dynamicTypeSize, type)).sizeThatFits(in: CGSize(width: width, height: 1000))
    }

    @Test func itFitsAPhoneAndStopsAtItsWidest() {
        #expect(abs(size(96).width - 96) <= 1, "\(size(96))")
        #expect(abs(size(358).width - IsometricScene.maxWidth) <= 1, "\(size(358))")
        #expect(size(358) == size(358, .accessibility5))
    }
}
#endif
