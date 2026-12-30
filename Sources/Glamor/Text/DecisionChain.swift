import SwiftUI

/// One step of a `DecisionChain`: an icon, a title, an optional quiet line and an optional key ("r-1"), and its role.
public struct DecisionStep: Sendable {
    public enum Role: Sendable, CaseIterable {
        /// Looked at, and it did not decide ("No rule for curl").
        case checked
        /// The step that decided the verdict.
        case decided
        /// Not needed: an earlier step decided first.
        case skipped
    }

    /// An SF Symbol name; the line set's icon of the same name on other platforms.
    public let symbol: String
    public let title: String
    public let detail: String?
    /// A short id shown in mono on a chip after the detail (a rule's id).
    public let key: String?
    public let role: Role

    public init(symbol: String, title: String, detail: String? = nil, key: String? = nil, role: Role) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.key = key
        self.role = role
    }
}

/// The decision chain: a short ordered list of how a verdict was reached (the rules, a rule that matched with its id, a
/// built-in switch, the mode), top to bottom in the order the steps ran.
///
/// - The deciding step's icon takes the verdict's colour (`G.ok`, `G.danger`, 3:1 or more as a shape on a card); every
///   other icon is `text3`. The colour is never the only sign: the deciding step's title is semibold, and VoiceOver
///   says "decided here" after it.
/// - A skipped step's title is `text2` at the regular weight, so it reads as not used.
/// - Each step is one VoiceOver element, "Rule 1 matched, Deny wget r-1"; the icon is hidden. No control, no motion.
public struct DecisionChain: View {
    public let verdict: VerdictPill.Verdict
    public let steps: [DecisionStep]

    /// Between two steps.
    public static let rowGap = G.Space.s12
    /// The icon's box.
    public static let iconSide = G.Icon.md
    /// Icon to words.
    public static let iconGap = G.Space.labelIcon
    /// Title to the line under it.
    static let lineGap = G.Space.s2

    #if os(iOS)
    @ScaledMetric(relativeTo: .subheadline) private var scaledIconSide: CGFloat = DecisionChain.iconSide
    #endif

    public init(verdict: VerdictPill.Verdict, steps: [DecisionStep]) {
        self.verdict = verdict
        self.steps = steps
    }

    /// The icon's colour for a step.
    static func iconTone(_ role: DecisionStep.Role, verdict: VerdictPill.Verdict) -> Color {
        role == .decided ? VerdictPill.tone(verdict) : G.text3
    }

    /// The title's colour for a step.
    static func titleTone(_ role: DecisionStep.Role) -> Color {
        role == .skipped ? G.text2 : G.text
    }

    /// What VoiceOver reads for a step: its words, the key after the detail.
    static func spoken(_ step: DecisionStep) -> String {
        let line = [step.detail, step.key].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        return line.isEmpty ? step.title : step.title + ", " + line
    }

    /// What VoiceOver says after a step: "decided here" for the deciding one, nothing for the others.
    static func spokenValue(_ step: DecisionStep, language: String? = nil) -> String {
        step.role == .decided ? GlamorText.string(.chainDecided, language: language) : ""
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) {
            // By position: a row holds no state of its own, and the caller passes the whole list again.
            ForEach(Array(steps.enumerated()), id: \.offset) { row($0.element) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func row(_ step: DecisionStep) -> some View {
        HStack(alignment: .top, spacing: G.Space.labelIcon) {
            icon(step)
            VStack(alignment: .leading, spacing: Self.lineGap) {
                title(step)
                if step.detail != nil || step.key != nil { line(step) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(step))
        .accessibilityValue(Self.spokenValue(step))
        .accessibilityAddTraits(.isStaticText)
    }

    #if os(macOS)
    private func icon(_ step: DecisionStep) -> some View {
        Image(systemName: step.symbol).icon(Self.iconSide, weight: .medium)
            .foregroundStyle(Self.iconTone(step.role, verdict: verdict))
    }

    private func title(_ step: DecisionStep) -> some View {
        Text(step.title).textStyle(step.role == .skipped ? .body : .bodyStrong)
            .foregroundStyle(Self.titleTone(step.role))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func line(_ step: DecisionStep) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: G.Space.s4) {
            if let detail = step.detail {
                Text(detail).textStyle(.caption).foregroundStyle(G.text2).fixedSize(horizontal: false, vertical: true)
            }
            if let key = step.key {
                Text(key).textStyle(.monoS).foregroundStyle(G.text2)
                    .padding(.horizontal, G.Space.s4)
                    .background(G.subtle, in: RoundedRectangle(cornerRadius: G.Radius.r4, style: .continuous))
                    .fixedSize()
            }
        }
    }
    #else
    private func icon(_ step: DecisionStep) -> some View {
        Image(systemName: step.symbol).font(G.body.weight(.medium))
            .frame(width: scaledIconSide, height: scaledIconSide)
            .foregroundStyle(Self.iconTone(step.role, verdict: verdict))
            // Centred on the title's first line (15 point text on a line of about 20).
            .padding(.top, G.Space.s2)
            .accessibilityHidden(true)
    }

    private func title(_ step: DecisionStep) -> some View {
        Text(step.title).font(step.role == .skipped ? G.body : G.bodyStrong)
            .foregroundStyle(Self.titleTone(step.role))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func line(_ step: DecisionStep) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: G.Space.s4) {
            if let detail = step.detail {
                Text(detail).font(G.caption).foregroundStyle(G.text2).fixedSize(horizontal: false, vertical: true)
            }
            if let key = step.key {
                Text(key).font(G.monoTiny).foregroundStyle(G.text2)
                    .padding(.horizontal, G.Space.s4)
                    .background(G.subtle, in: RoundedRectangle(cornerRadius: G.Radius.r4, style: .continuous))
                    .fixedSize()
            }
        }
    }
    #endif
}
