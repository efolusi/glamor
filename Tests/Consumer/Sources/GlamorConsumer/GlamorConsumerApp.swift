import AppKit
import Glamor
import SwiftUI

/// `GlamorConsumer` opens the window. `GlamorConsumer --self-check` mounts the same view in a bare host without opening a window,
/// reads its size, prints one line and exits 0, or exits 1 with the reason. The release gate runs the second form.
@main
struct GlamorConsumerApp: App {
    init() {
        if CommandLine.arguments.contains("--self-check") { exit(SelfCheck.run()) }
    }

    var body: some Scene {
        WindowGroup { ConsumerView() }
            .windowResizability(.contentMinSize)
    }
}

@MainActor
enum SelfCheck {
    static func run() -> Int32 {
        let host = NSHostingView(rootView: ConsumerView())
        let size = host.fittingSize
        guard size.width >= G.Width.windowMin, size.height >= G.Height.windowMin else {
            print("self-check FAIL: the view fits in \(size), under the window minimum")
            return 1
        }
        print("self-check PASS: window \(Int(size.width))x\(Int(size.height))")
        return 0
    }
}
