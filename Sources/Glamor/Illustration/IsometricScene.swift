import SwiftUI

/// A small isometric picture of something that passes a gate: a source, a gate in the accent, and a destination on one slab.
/// It says at a glance what the words beside it say, in a card's corner or above an empty state.
///
/// - It is drawn from the `illustration*` tokens, so light, dark and a product's own accent reach it. No image file.
/// - Every link lies on the ground from the centre of one part to the centre of the other, under both, so its ends never show.
/// - It fills the width it is given, up to `maxWidth`, and keeps its shape; every variant has the same frame.
/// - VoiceOver skips it, because the words beside it say the same. Give it a `label` only where no words do.
/// - Right to left it is mirrored, because it shows a direction. The light still comes from the same side.
public struct IsometricScene: View {
    /// What the gate does. The shape differs in each one, not only the colour.
    public enum Variant: Sendable, CaseIterable {
        /// A link runs through the gate to the destination.
        case allowed
        /// The link ends at a block in the gate.
        case denied
        /// One link runs through and a second one ends at a block.
        case mixed
        /// Nothing has come yet: no link, and a lamp over the gate.
        case empty
        /// The gate is off: plain faces, and a sparse grey link that ends at its sill.
        case stopped
        /// The gate needs attention: the link ends at a sill in the warning colour.
        case warning
    }

    public let variant: Variant
    /// What VoiceOver says, as a picture, in the app's words. Nil or empty: VoiceOver skips it.
    public let label: String?
    /// True runs the dashes along the links once, the first time the window can be seen.
    public let runsLinks: Bool
    /// The widest it draws; give it a smaller width with `.frame(width:)`.
    public static let maxWidth: CGFloat = 220

    /// Told once, when the links start to run, for a test.
    var onRun: (() -> Void)?
    @State private var hasRun = false
    @Environment(\.accentTheme) private var accent
    @Environment(\.layoutDirection) private var direction
    #if os(macOS)
    @Environment(\.windowSight) private var sight
    #else
    @Environment(\.scenePhase) private var scenePhase
    #endif

    public init(_ variant: Variant, label: String? = nil, runsLinks: Bool = false) {
        self.variant = variant
        self.label = label
        self.runsLinks = runsLinks
    }

    public var body: some View {
        picture
            .aspectRatio(ScenePlan.frame.width / ScenePlan.frame.height, contentMode: .fit)
            .frame(idealWidth: Self.maxWidth, maxWidth: Self.maxWidth)
            .background { if runsLinks { watcher } }
            .allowsHitTesting(false)
            .modifier(ScenePictureName(label: label))
    }

    private var picture: some View {
        let plan = ScenePlan(variant)
        let inks = SceneInks(accent: accent)
        let mirrored = direction == .rightToLeft
        // The ground first, then the links, then every part over them.
        return ZStack {
            Canvas { context, size in
                plan.ground.draw(in: &context, SceneProjection(size: size, mirrored: mirrored), inks)
            }
            ForEach(plan.links.indices, id: \.self) { i in
                SceneLinkShape(link: plan.links[i], mirrored: mirrored, run: hasRun ? 1 : 0).fill(inks.link(plan.links[i].tone))
            }
            Canvas { context, size in
                let projection = SceneProjection(size: size, mirrored: mirrored)
                for box in plan.boxes { box.draw(in: &context, projection, inks) }
                if let lamp = plan.lamp {
                    let centre = projection.point(lamp), r = CGFloat(ScenePlan.lampRadius * projection.scale)
                    let circle = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r))
                    context.fill(circle, with: .color(inks.faces(.accent).left))
                    context.stroke(circle, with: .color(inks.ink), lineWidth: projection.line(ScenePlan.edgeLine))
                }
            }
        }
        // The drawing mirrors itself, so nothing else may.
        .environment(\.layoutDirection, .leftToRight)
        .gAnimation(.progress, value: hasRun)
    }

    private func start() {
        guard !hasRun else { return }
        hasRun = true
        onRun?()
    }

    #if os(macOS)
    /// Starts the links when the window is seen, so a covered or minimised window moves nothing.
    private var watcher: some View {
        WindowVisibility(isVisible: Binding(get: { hasRun }, set: { if $0 { start() } }), sight: sight)
    }
    #else
    /// Starts the links when the app is in front, so a scene in the background moves nothing.
    private var watcher: some View {
        Color.clear.onChange(of: scenePhase, initial: true) { _, phase in if phase == .active { start() } }
    }
    #endif
}

/// One picture with the app's words, or nothing at all to VoiceOver.
private struct ScenePictureName: ViewModifier {
    let label: String?
    func body(content: Content) -> some View {
        if let label, !label.isEmpty {
            content.accessibilityElement(children: .ignore).accessibilityLabel(label).accessibilityAddTraits(.isImage)
        } else {
            content.accessibilityHidden(true)
        }
    }
}

// MARK: Geometry

/// A point in the scene's own units: x runs down to the right on screen, y down to the left, z up.
struct ScenePoint: Equatable, Sendable {
    var x, y, z: Double

    /// Isometric, both ground axes 30 degrees below the horizontal. One unit along any axis is one unit long on screen.
    var projected: CGPoint { CGPoint(x: (x - y) * (3.0.squareRoot() / 2), y: (x + y) / 2 - z) }
}

/// A box that stands at `x`, `y`, `z` and reaches `w` along x, `d` along y and `h` up.
struct SceneBox: Equatable, Sendable {
    enum Look: Sendable { case ground, plain, accent, off, danger, warn }
    var x, y, z, w, d, h: Double
    var look: Look

    /// The middle of its footprint, where a link ends.
    var centre: ScenePoint { ScenePoint(x: x + w / 2, y: y + d / 2, z: z) }

    var corners: [ScenePoint] {
        var all: [ScenePoint] = []
        for cx in [x, x + w] {
            for cy in [y, y + d] {
                for cz in [z, z + h] { all.append(ScenePoint(x: cx, y: cy, z: cz)) }
            }
        }
        return all
    }

    func draw(in context: inout GraphicsContext, _ projection: SceneProjection, _ inks: SceneInks) {
        let (x1, y1, z1) = (x + w, y + d, z + h)
        let faces = inks.faces(look)
        // Mirrored, the face along y is on the right. The colour goes by the side it shows on, so the light stays where it was.
        let alongX = projection.mirrored ? faces.right : faces.left
        let alongY = projection.mirrored ? faces.left : faces.right
        let sides: [(Color, [ScenePoint])] = [
            (faces.top, [ScenePoint(x: x, y: y, z: z1), ScenePoint(x: x1, y: y, z: z1), ScenePoint(x: x1, y: y1, z: z1), ScenePoint(x: x, y: y1, z: z1)]),
            (alongX, [ScenePoint(x: x, y: y1, z: z), ScenePoint(x: x1, y: y1, z: z), ScenePoint(x: x1, y: y1, z: z1), ScenePoint(x: x, y: y1, z: z1)]),
            (alongY, [ScenePoint(x: x1, y: y, z: z), ScenePoint(x: x1, y: y1, z: z), ScenePoint(x: x1, y: y1, z: z1), ScenePoint(x: x1, y: y, z: z1)]),
        ]
        for (color, points) in sides {
            var path = Path()
            path.addLines(points.map(projection.point))
            path.closeSubpath()
            context.fill(path, with: .color(color))
            context.stroke(path, with: .color(inks.ink), style: StrokeStyle(lineWidth: projection.line(ScenePlan.edgeLine), lineJoin: .round))
        }
    }
}

/// A dashed line on the ground through `points`, from the centre of one part to the centre of another.
struct SceneLink: Equatable, Sendable {
    enum Tone: Sendable { case ok, danger, warn, off }
    var points: [ScenePoint]
    var tone: Tone
    /// How far along the link it leaves the part it starts under. A whole dash begins there.
    var exit: Double

    /// A dash and the gap after it. A stopped link is sparser.
    var dash: [Double] { tone == .off ? [2, 4] : [3, 3] }
    var period: Double { dash.reduce(0, +) }

    /// Where the dashes start. They move on by whole periods, so the picture before the run and after it is the same. Never
    /// below 0: a stroke takes no negative phase.
    func phase(run: Double) -> Double {
        ScenePlan.runPeriods * period * (2 - run) - exit
    }
}

/// The parts of one variant and where they stand.
struct ScenePlan: Sendable {
    static let edgeLine = 1.2
    static let linkLine = 1.6
    static let lampRadius = 2.6
    /// How many dashes a link moves on in its one run.
    static let runPeriods = 4.0

    static let slab = SceneBox(x: 0, y: 0, z: 0, w: 134, d: 70, h: 6, look: .ground)
    /// The height of the ground that the parts stand on and the links lie on.
    static let floor = slab.h
    static let source = SceneBox(x: 10, y: 24, z: floor, w: 24, d: 22, h: 14, look: .plain)
    static let destination = SceneBox(x: 102, y: 23, z: floor, w: 22, d: 24, h: 24, look: .plain)
    static let farPost = SceneBox(x: 74, y: 13, z: floor, w: 6, d: 6, h: 30, look: .accent)
    static let nearPost = SceneBox(x: 74, y: 51, z: floor, w: 6, d: 6, h: 30, look: .accent)
    static let beam = SceneBox(x: 74, y: 11, z: floor + 30, w: 6, d: 48, h: 6, look: .accent)
    /// A low strip across the gate's opening.
    static func sill(_ look: SceneBox.Look) -> SceneBox { SceneBox(x: 74, y: 19, z: floor, w: 6, d: 32, h: 2, look: look) }
    /// A block in the opening, its middle at `y`.
    static func stop(y: Double) -> SceneBox { SceneBox(x: 74, y: y - 3, z: floor, w: 6, d: 6, h: 5, look: .danger) }

    let ground = ScenePlan.slab
    /// Every part on the ground, back to front.
    let boxes: [SceneBox]
    let links: [SceneLink]
    let lamp: ScenePoint?

    init(_ variant: IsometricScene.Variant) {
        typealias P = ScenePlan
        let middle = P.source.centre.y
        // What stands in the opening, the links, and the lamp.
        var inGate: [SceneBox] = [], links: [SceneLink] = [], lamp: ScenePoint?
        switch variant {
        case .allowed:
            links = [P.link(to: P.destination, .ok)]
        case .denied:
            inGate = [P.stop(y: middle)]
            links = [P.link(to: inGate[0], .danger)]
        case .mixed:
            // The second link bends under the source, out of sight, and leaves it 9 nearer, clear of the first.
            inGate = [P.stop(y: middle + 9)]
            links = [P.link(to: P.destination, .ok), P.link(to: inGate[0], .danger)]
        case .empty:
            lamp = ScenePoint(x: P.beam.centre.x, y: P.beam.centre.y, z: P.beam.z + P.beam.h + 10)
        case .stopped:
            inGate = [P.sill(.off)]
            links = [P.link(to: inGate[0], .off)]
        case .warning:
            inGate = [P.sill(.warn)]
            links = [P.link(to: inGate[0], .warn)]
        }
        func gate(_ box: SceneBox) -> SceneBox {
            var box = box
            if variant == .stopped { box.look = .off }
            return box
        }
        boxes = [P.source, gate(P.farPost)] + inGate + [gate(P.nearPost), gate(P.beam), P.destination]
        self.links = links
        self.lamp = lamp
    }

    /// A link from the middle of the source to the middle of `part`, along the two ground axes with at most one bend.
    static func link(to part: SceneBox, _ tone: SceneLink.Tone) -> SceneLink {
        let from = source.centre, to = part.centre
        let aside = abs(to.y - from.y)
        let bend = aside > 0 ? [ScenePoint(x: from.x, y: to.y, z: floor)] : []
        return SceneLink(points: [from] + bend + [to], tone: tone, exit: aside + source.w / 2)
    }

    /// The same for every variant, so a change of variant never moves the picture: all the corners, the lamp and the lines' width.
    static let frame: CGRect = {
        let plans = IsometricScene.Variant.allCases.map(ScenePlan.init)
        var points = (plans.flatMap(\.boxes) + [slab]).flatMap(\.corners).map(\.projected)
        for lamp in plans.compactMap(\.lamp) {
            points.append(CGPoint(x: lamp.projected.x, y: lamp.projected.y - CGFloat(lampRadius)))
        }
        let xs = points.map(\.x), ys = points.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!).insetBy(dx: -2, dy: -2)
    }()
}

/// Scene units to points: `ScenePlan.frame` fitted into `size` and centred, mirrored left to right when asked.
struct SceneProjection {
    let scale: Double
    let mirrored: Bool
    private let origin: CGPoint
    private let size: CGSize

    init(size: CGSize, mirrored: Bool) {
        let frame = ScenePlan.frame
        let fit: CGFloat = min(size.width / frame.width, size.height / frame.height)
        scale = Double(fit)
        origin = CGPoint(x: size.width / 2 - frame.midX * fit, y: size.height / 2 - frame.midY * fit)
        self.size = size
        self.mirrored = mirrored
    }

    func point(_ p: ScenePoint) -> CGPoint {
        let flat = p.projected
        let x = origin.x + flat.x * CGFloat(scale)
        return CGPoint(x: mirrored ? size.width - x : x, y: origin.y + flat.y * CGFloat(scale))
    }

    /// A line's width in points: it scales with the picture and is never thinner than 1.
    func line(_ width: Double) -> Double { max(1, width * scale) }
}

/// The dashes of one link. A `Shape`, so that `run` can be animated from 0 to 1.
struct SceneLinkShape: Shape {
    let link: SceneLink
    let mirrored: Bool
    var run: Double

    var animatableData: Double {
        get { run }
        set { run = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let projection = SceneProjection(size: rect.size, mirrored: mirrored)
        guard projection.scale > 0 else { return Path() }
        var path = Path()
        path.addLines(link.points.map(projection.point))
        return path.strokedPath(StrokeStyle(lineWidth: projection.line(ScenePlan.linkLine), lineJoin: .round,
                                            dash: link.dash.map { CGFloat($0 * projection.scale) }, dashPhase: CGFloat(link.phase(run: run) * projection.scale)))
    }
}

// MARK: Colours

/// The colours of a scene in one accent.
struct SceneInks {
    struct Faces { let top, left, right: Color }
    let accent: AccentTheme

    var ink: Color { G.illustrationInk }

    func faces(_ look: SceneBox.Look) -> Faces {
        switch look {
        case .ground, .off: Faces(top: G.subtle, left: G.illustrationFaceLeft, right: G.illustrationFaceRight)
        case .plain: Faces(top: G.illustrationFaceTop, left: G.illustrationFaceLeft, right: G.illustrationFaceRight)
        case .accent:
            Faces(top: Color(accent.illustration.top), left: Color(accent.illustration.left), right: Color(accent.illustration.right))
        case .danger: Faces(top: G.danger, left: G.danger, right: G.danger)
        case .warn: Faces(top: G.warn, left: G.warn, right: G.warn)
        }
    }

    func link(_ tone: SceneLink.Tone) -> Color {
        switch tone {
        case .ok: G.ok
        case .danger: G.danger
        case .warn: G.warn
        case .off: G.text3
        }
    }
}

extension AccentTheme {
    /// The three faces of the accent object, the same in light and dark as design-tokens' `illustrationAccent*`.
    ///
    /// Another accent takes the tokens' mixes of its light value. Its left face has the copper's lightness instead of its own:
    /// a dark accent would otherwise be darker than the shaded right face, and the block would read inside out.
    var illustration: (top: ColorPair, left: ColorPair, right: ColorPair) {
        typealias T = GlamorTokens.Color
        if self == .copper { return (T.illustrationAccentTop, T.illustrationAccentLeft, T.illustrationAccentRight) }
        func face(_ mix: Mix) -> ColorPair {
            let value = Self.apply(mix, to: light)
            return ColorPair(light: value, dark: value)
        }
        return (face(Mix(l: 0.809, k: 0.79, n: -1)), face(Mix(l: Self.oklch(T.accent.light).0, k: 1, n: 0)), face(Mix(l: 0.466, k: 0.85, n: 5)))
    }
}
