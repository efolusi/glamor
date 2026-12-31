#if os(iOS)
import SwiftUI
import UIKit

/// A change or a check the person started did not happen: an icon and the words, in danger, where they
/// acted. VoiceOver hears it once, when it happens: the screen says it with `resultFeedback` or
/// `announcesFailure`, not this row, which appears again each time it scrolls back into view.
public struct FailureLine: View {
    public let text: String
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: G.Space.labelIcon) {
            Image(systemName: "xmark.circle.fill").accessibilityHidden(true)
            Text(DisplayText.clean(text))
        }
        .font(G.small).foregroundStyle(G.danger)
        .fixedSize(horizontal: false, vertical: true)
    }

    public init(text: String) {
        self.text = text
    }
}

/// A loading row that shows only after 300 ms, so a quick answer never flashes one (motion
/// decision, 2026-11-15). The system spinner and the words: it has no band, a spinner row is not a skeleton.
public struct DelayedProgress: View {
    public let text: String
    @State private var shown = false
    public var body: some View {
        HStack(spacing: G.Space.s8) {
            if shown {
                ProgressView()
                Text(text).foregroundStyle(G.text3)
            }
        }
        .frame(minHeight: G.Height.row20)
        .accessibilityElement(children: .combine)
        .task {
            try? await Task.sleep(for: PhoneMotion.loadingDelay)
            shown = true
        }
    }

    public init(text: String) {
        self.text = text
    }
}

/// A small spinner at the end of a button's row (Refresh, Verify the Record): nothing for 300 ms, then at
/// least 500 ms, so a quick answer never flashes it. Its place is kept, so the label never moves.
public struct DelayedSpinner: View {
    public let isBusy: Bool
    @State private var shown = false
    @State private var shownAt = ContinuousClock.now
    public var body: some View {
        ProgressView()
            .opacity(shown ? 1 : 0)
            .accessibilityHidden(!shown)
            .task(id: isBusy) {
                if isBusy {
                    guard !shown else { return }
                    try? await Task.sleep(for: PhoneMotion.loadingDelay)
                    if Task.isCancelled { return }
                    shownAt = .now
                    shown = true
                } else if shown {
                    try? await Task.sleep(for: PhoneMotion.holdLeft(shownFor: shownAt.duration(to: .now)))
                    if Task.isCancelled { return }
                    shown = false
                }
            }
    }

    public init(isBusy: Bool) {
        self.isBusy = isBusy
    }
}

/// The skeleton of a list that has not answered yet: placeholder rows in the shape of the real ones, shown after 300 ms.
/// They move as the Mac's `Skeleton` does: a band sweeps over each shape in the reading direction, and with Reduce Motion the
/// shapes pulse in place instead, so the list never reads as hung. VoiceOver hears the words instead.
public struct ListSkeleton: View {
    public let text: String
    public var rows: Int = 4
    /// Nil follows the system's Reduce Motion, which a test cannot switch.
    var reducesMotion: Bool?
    /// Told each frame a row draws, for a test.
    var onFrame: ((SkeletonMotion, Double) -> Void)?
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public var body: some View {
        let motion = SkeletonMotion.resolved(reduceMotion: reducesMotion ?? reduceMotion)
        List {
            if shown {
                Section {
                    ForEach(0..<rows, id: \.self) { _ in
                        TimelineView(G.Motion.loopClock(paused: motion == .still)) { context in
                            let phase = motion.phase(at: context.date)
                            let _ = onFrame?(motion, phase)
                            ListSkeletonRow(motion: motion, phase: phase)
                        }
                    }
                } header: { Text(text).textCase(nil) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .task {
            try? await Task.sleep(for: PhoneMotion.loadingDelay)
            shown = true
        }
    }

    public init(text: String, rows: Int = 4) {
        self.text = text
        self.rows = rows
    }
}

/// One frame of a `ListSkeleton` row: a tile and two lines. Each line is as wide as the hidden words under it, so it grows with
/// Dynamic Type as the real row does.
struct ListSkeletonRow: View {
    let motion: SkeletonMotion
    let phase: Double

    var body: some View {
        HStack(spacing: G.Space.s12) {
            SkeletonFace(motion: motion, phase: phase, width: G.Tile.t32, height: G.Tile.t32, radius: G.Radius.r8)
            VStack(alignment: .leading, spacing: G.Space.s4) {
                line(Text(GlamorText.string(.skeletonItemName)).font(G.bodyStrong))
                line(Text(GlamorText.string(.skeletonDetailLine)).font(G.monoSmall))
            }
        }
    }

    private func line(_ words: Text) -> some View {
        words.lineLimit(1).hidden().overlay {
            GeometryReader { room in
                SkeletonFace(motion: motion, phase: phase, width: room.size.width, height: room.size.height)
            }
            .padding(.vertical, G.Space.s2)
        }
    }
}

/// A Copy button's answer: "Copied" for hold-confirm (1.5 s, as on the Mac), said to VoiceOver, with the success haptic.
@MainActor func announceCopied(_ copied: Binding<Bool>) {
    copied.wrappedValue = true
    saidCopied()
    Task {
        try? await Task.sleep(for: PhoneMotion.confirmHold)
        copied.wrappedValue = false
    }
}

/// A Copy in a menu or a swipe, which has no button to say "Copied" on: the text goes to the
/// pasteboard, VoiceOver hears "Copied" and the success haptic plays.
@MainActor func copyAndSay(_ text: String) {
    UIPasteboard.general.string = text
    saidCopied()
}

@MainActor private func saidCopied() {
    AccessibilityNotification.Announcement(GlamorText.string(.copied)).post()
    UINotificationFeedbackGenerator().notificationOccurred(.success)
}

public extension View {
    /// The iPhone's answer to a result the person started (motion decision): the success haptic
    /// each time `done` goes up; the error haptic and VoiceOver hearing `failure` each time `failed`
    /// goes up, also when the same failure happens twice. The system leaves the haptics out when the
    /// person turned System Haptics off.
    func resultFeedback(done: Int, failed: Int, failure: String?) -> some View {
        sensoryFeedback(.success, trigger: done)
            .sensoryFeedback(.error, trigger: failed)
            .onChange(of: failed) { _, _ in
                if let failure { AccessibilityNotification.Announcement(DisplayText.clean(failure)).post() }
            }
    }

    /// VoiceOver hears a read's failure when it happens, not each time its row scrolls back into view.
    func announcesFailure(_ text: String?) -> some View {
        onChange(of: text) { _, now in
            if let now { AccessibilityNotification.Announcement(DisplayText.clean(now)).post() }
        }
    }
}
#endif
