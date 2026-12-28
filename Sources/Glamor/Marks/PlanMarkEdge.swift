import SwiftUI

/// The outline of a `PlanMark`: a hairline capsule, drawn inside the mark's bounds, solid or dashed.
struct PlanMarkEdge: View {
    let mark: PlanMark
    @Environment(\.accentTheme) private var accent

    var body: some View {
        Capsule().strokeBorder(mark.edge(accent), style: StrokeStyle(lineWidth: G.Line.hair, dash: mark.dash))
    }
}
