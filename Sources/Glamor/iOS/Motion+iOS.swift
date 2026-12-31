#if os(iOS)
import SwiftUI

// The phone's own transition. Its tokens, gAnimation and gTransition are the Mac's: Sources/Glamor/Motion/Motion.swift.

public extension View {
    /// A cover that hides content (the app switcher's privacy cover): it is there at once, so nothing shows
    /// through while it arrives, and fades away over motion-fast. Pair it with gAnimation(.fast, value:).
    func mkCoverTransition() -> some View {
        transition(.asymmetric(insertion: .identity, removal: .opacity))
    }
}
#endif
