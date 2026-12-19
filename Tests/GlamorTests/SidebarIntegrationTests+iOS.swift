#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import Glamor

/// GL81, kind 3, on iOS: the sidebar rows mounted as a phone app mounts them, in a real `UIWindow` with a `UIHostingController`:
/// `SidebarItem`s (one with a count) in a stack, as in the list inside an area. Read from the accessibility tree UIKit publishes for
/// them, as VoiceOver reads it: names, values, the selected trait, the touch target's size, the order, and what an activate does.
/// iOS has no `Sidebar`, `ProfileCard` or form components (they are Mac files), so the rows are the part of the three areas that ships here.
/// Run on a simulator by `scripts/test-ios.sh` (the release gate and CI), not by `swift test`.
@MainActor
struct SidebarIntegrationTestsIOS {
    struct Node {
        let element: NSObject
        let label: String
        let value: String
        let traits: UIAccessibilityTraits
        let frame: CGRect
    }

    struct Rows: View {
        @State var selection = "home"
        var body: some View {
            VStack(spacing: G.Space.s4) {
                SidebarItem("Home", symbol: "house", isSelected: selection == "home") { selection = "home" }
                SidebarItem("Host", symbol: "desktopcomputer", isSelected: selection == "host") { selection = "host" }
                SidebarItem("Copy", symbol: "doc.on.doc", isSelected: selection == "copy",
                            count: SidebarCount(2, spoken: "2 transfers running")) { selection = "copy" }
            }
            .padding(G.Space.s12)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private let size = CGSize(width: 390, height: 844)

    private func mount() async -> (window: UIWindow, controller: UIHostingController<Rows>) {
        let controller = UIHostingController(rootView: Rows())
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = controller
        window.isHidden = false
        controller.loadViewIfNeeded()
        controller.view.frame = window.bounds
        await settle(window)
        // SwiftUI publishes its accessibility elements only on a device where an assistive technology or automation is enabled
        // (the simulator settings ApplicationAccessibilityEnabled and AutomationEnabled). A fresh simulator has neither, so the
        // tree reads empty whatever the rows are: say so, instead of letting the first check fail with an empty tree.
        if controller.view.accessibilityElements?.isEmpty ?? true, controller.view.accessibilityElementCount() <= 0 {
            Issue.record("SwiftUI published no accessibility elements: this simulator has ApplicationAccessibilityEnabled and AutomationEnabled off (scripts/test-ios.sh sets them on a fresh one)")
        }
        return (window, controller)
    }

    private func settle(_ window: UIWindow) async {
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(50))
            window.layoutIfNeeded()
            window.rootViewController?.view.layoutIfNeeded()
        }
    }

    /// Every accessibility element under `object`, top to bottom as UIKit lists them.
    private func nodes(in object: NSObject, into found: inout [Node], depth: Int = 0) {
        guard depth < 40 else { return }
        if object.isAccessibilityElement {
            found.append(Node(element: object, label: object.accessibilityLabel ?? "", value: object.accessibilityValue ?? "",
                              traits: object.accessibilityTraits, frame: object.accessibilityFrame))
            return
        }
        var children: [NSObject] = (object.accessibilityElements ?? []).compactMap { $0 as? NSObject }
        let count = object.accessibilityElementCount()
        if children.isEmpty, count != NSNotFound, count > 0 {
            children = (0..<count).compactMap { object.accessibilityElement(at: $0) as? NSObject }
        }
        if children.isEmpty, let view = object as? UIView { children = view.subviews }
        for child in children { nodes(in: child, into: &found, depth: depth + 1) }
    }

    private func tree(_ window: UIWindow) -> [Node] {
        var found: [Node] = []
        if let root = window.rootViewController?.view { nodes(in: root, into: &found) }
        return found.sorted { $0.frame.minY < $1.frame.minY }
    }

    private func dump(_ nodes: [Node]) -> String {
        nodes.map { "\(type(of: $0.element)) \"\($0.label)\" value \"\($0.value)\" traits \($0.traits.rawValue) \($0.frame.integral)" }.joined(separator: "\n")
    }

    @Test func theRowsAreReadTopToBottomWithTheirNamesAndTheCountsWords() async throws {
        let (window, _) = await mount()
        let found = tree(window)
        #expect(found.map(\.label) == ["Home", "Host", "Copy"], "the tree:\n\(dump(found))")
        #expect(found.map(\.value) == ["", "", "2 transfers running"], "the tree:\n\(dump(found))")
        #expect(found.allSatisfy { $0.traits.contains(.button) }, "every row is a button:\n\(dump(found))")
    }

    @Test func everyRowIsATouchTargetAndFillsTheListsWidth() async throws {
        let (window, _) = await mount()
        let found = tree(window)
        try #require(found.count == 3, "the tree:\n\(dump(found))")
        for node in found {
            #expect(node.frame.height >= G.touch, "\(node.label) \(node.frame)")
            #expect(abs(node.frame.width - (size.width - 2 * G.Space.s12)) < 1, "\(node.label) \(node.frame)")
        }
        #expect(found[1].frame.minY >= found[0].frame.maxY, "the rows do not overlap: \(found.map(\.frame))")
    }

    @Test func theChosenRowSaysSelectedAndActivatingAnotherMovesIt() async throws {
        let (window, _) = await mount()
        func chosen() -> [String] { tree(window).filter { $0.traits.contains(.selected) }.map(\.label) }
        #expect(chosen() == ["Home"], "the tree:\n\(dump(tree(window)))")
        let host = try #require(tree(window).first { $0.label == "Host" })
        #expect(host.element.accessibilityActivate(), "the row did not activate")
        await settle(window)
        #expect(chosen() == ["Host"], "the tree:\n\(dump(tree(window)))")
    }
}
#endif
