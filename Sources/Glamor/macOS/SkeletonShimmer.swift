#if os(macOS)
import SwiftUI

/// The moving part of a `Skeleton`: its face on the loop's clock, paused while its window cannot be seen.
struct SkeletonLoop: View {
    let motion: SkeletonMotion
    let width: CGFloat
    let height: CGFloat
    @Environment(\.windowSight) private var sight
    @State private var onScreen = false

    var body: some View {
        if motion == .still {
            SkeletonFace(motion: motion, phase: 0, width: width, height: height)
        } else {
            TimelineView(G.Motion.loopClock(paused: !onScreen)) { context in
                SkeletonFace(motion: motion, phase: motion.phase(at: context.date), width: width, height: height)
            }
            .background(WindowVisibility(isVisible: $onScreen, sight: sight))
        }
    }
}

/// Says whether a window can be seen. The system's answer is its occlusion state, which says "not visible" while the window is
/// minimised, hidden with its app, fully covered or never shown. A test gives its own answer through `windowSight`.
class WindowSight {
    @MainActor func isSeen(_ window: NSWindow) -> Bool { window.occlusionState.contains(.visible) }
}

private struct WindowSightKey: EnvironmentKey {
    static let defaultValue = WindowSight()
}

extension EnvironmentValues {
    /// Where a skeleton learns whether its window can be seen.
    var windowSight: WindowSight {
        get { self[WindowSightKey.self] }
        set { self[WindowSightKey.self] = newValue }
    }
}

/// Tells whether the window that holds this view can be seen, when it moves to a window and whenever the window's occlusion
/// changes. A skeleton pauses its loop while it cannot, so it costs nothing.
struct WindowVisibility: NSViewRepresentable {
    @Binding var isVisible: Bool
    let sight: WindowSight

    func makeNSView(context: Context) -> Watcher { Watcher() }

    func updateNSView(_ watcher: Watcher, context: Context) {
        let binding = $isVisible
        watcher.report = { visible in if binding.wrappedValue != visible { binding.wrappedValue = visible } }
        watcher.sight = sight
        watcher.check()
    }

    final class Watcher: NSView {
        var report: (Bool) -> Void = { _ in }
        var sight = WindowSight()
        private var observer: NSObjectProtocol?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = window.map {
                NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: $0, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.check() }
                }
            }
            check()
        }

        /// Reports on the next turn of the run loop: SwiftUI may be updating its views when AppKit calls in here.
        func check() {
            let visible = window.map { sight.isSeen($0) } ?? false
            DispatchQueue.main.async { [weak self] in self?.report(visible) }
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}
#endif
