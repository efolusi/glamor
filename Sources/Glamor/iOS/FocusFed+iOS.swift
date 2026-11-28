#if os(iOS)
import SwiftUI

public extension View {
    /// The Mac feeds a `Button`'s keyboard focus to the ring its style draws (`Focus.swift`). iOS draws no ring of its own, so
    /// this is the view itself: shared code (`glassButton`) calls it on both platforms.
    func focusFed() -> some View { self }
}
#endif
