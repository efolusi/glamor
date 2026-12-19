#if os(macOS)
import AppKit
import SwiftUI

/// GL81, kind 3 (integration): a view mounted in a real `NSHostingView` inside a real `NSWindow` with the real parts around it,
/// read the way VoiceOver and the Tab key read it: the accessibility tree (role, name, value, frame, selected) and the sizes it
/// is laid out at. The window is never ordered on screen, so a run opens nothing on the screen of whoever runs it; a key press
/// needs a key window (the window check proves that on a built app), so a press here is the accessibility press, the action
/// VoiceOver performs.
@MainActor
final class HostedScene<Root: View> {
    let window: NSWindow
    let host: NSHostingView<Root>

    /// One element of the accessibility tree, with its frame in the hosting view's own coordinates (y down).
    struct Node {
        let element: NSObject
        let role: String
        let subrole: String
        let label: String
        let value: String
        let frame: CGRect
        let isSelected: Bool
        let depth: Int
        let typeName: String

        var isButton: Bool { role == NSAccessibility.Role.button.rawValue }
        /// What the element is called: its label, or for text its own words.
        var name: String { label.isEmpty ? value : label }
    }

    init(_ root: Root, size: CGSize) {
        Self.enableAccessibility()
        host = NSHostingView(rootView: root)
        window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
    }

    /// SwiftUI builds its accessibility tree only for a process that an assistive client has asked for it (VoiceOver, or the window
    /// check through the AX API). A test process has no such client, so every hosting view reads as empty until the process says
    /// "an assistive technology is attached": the attribute a client sets on the application (AXEnhancedUserInterface). This is
    /// in-process, needs no permission and no system setting, and lasts as long as the test process.
    private static func enableAccessibility() {
        (NSApplication.shared as NSObject).accessibilitySetValue(true as NSNumber, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    }

    /// Lets SwiftUI lay out and publish its accessibility elements: the same wait as the other mounted tests.
    func settle() async {
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(50))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
    }

    // MARK: Reading the tree
    //
    // SwiftUI's accessibility nodes are private classes that answer the accessibility selectors without declaring the AppKit
    // protocols, so a cast to `NSAccessibilityProtocol` fails. They are read by selector, the way the AX server reads them.

    private typealias FrameFunction = @convention(c) (AnyObject, Selector) -> NSRect
    private typealias BoolFunction = @convention(c) (AnyObject, Selector) -> Bool
    private typealias SetFunction = @convention(c) (AnyObject, Selector, AnyObject?) -> Void

    private static func object(_ target: NSObject, _ name: String) -> AnyObject? {
        let selector = NSSelectorFromString(name)
        return target.responds(to: selector) ? target.perform(selector)?.takeUnretainedValue() : nil
    }

    private static func bool(_ target: NSObject, _ name: String) -> Bool {
        let selector = NSSelectorFromString(name)
        guard target.responds(to: selector), let imp = target.method(for: selector) else { return false }
        return unsafeBitCast(imp, to: BoolFunction.self)(target, selector)
    }

    private static func frame(_ target: NSObject) -> NSRect {
        let selector = NSSelectorFromString("accessibilityFrame")
        guard target.responds(to: selector), let imp = target.method(for: selector) else { return .zero }
        return unsafeBitCast(imp, to: FrameFunction.self)(target, selector)
    }

    /// Every element under the hosting view, in the order the tree lists them (reading order), parents before children.
    func nodes() -> [Node] {
        var found: [Node] = []
        var seen = Set<ObjectIdentifier>()
        walk(host, depth: 0, into: &found, seen: &seen)
        return found
    }

    private func walk(_ target: NSObject, depth: Int, into found: inout [Node], seen: inout Set<ObjectIdentifier>) {
        guard depth < 40, seen.insert(ObjectIdentifier(target)).inserted else { return }
        if target !== host {
            let inWindow = window.convertFromScreen(Self.frame(target))
            found.append(Node(
                element: target,
                role: Self.object(target, "accessibilityRole") as? String ?? "",
                subrole: Self.object(target, "accessibilitySubrole") as? String ?? "",
                label: Self.object(target, "accessibilityLabel") as? String ?? "",
                value: Self.text(Self.object(target, "accessibilityValue")),
                frame: host.convert(inWindow, from: nil),
                isSelected: Self.bool(target, "isAccessibilitySelected"),
                depth: depth,
                typeName: String(describing: type(of: target))))
        }
        var children = (Self.object(target, "accessibilityChildren") as? [AnyObject] ?? []).compactMap { $0 as? NSObject }
        if children.isEmpty, let view = target as? NSView { children = view.subviews }
        for child in children { walk(child, depth: depth + 1, into: &found, seen: &seen) }
    }

    private static func text(_ value: AnyObject?) -> String {
        switch value {
        case let string as String: string
        case let number as NSNumber: number.stringValue
        default: ""
        }
    }

    /// The buttons of the tree, top to bottom (the order a Tab key visits them: macOS orders Tab stops by place on screen).
    func buttons() -> [Node] {
        nodes().filter(\.isButton).sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
    }

    /// The first node with this name (and role, when one is given).
    func node(named name: String, role: NSAccessibility.Role? = nil) -> Node? {
        nodes().first { $0.name == name && (role == nil || $0.role == role!.rawValue) }
    }

    /// The accessibility press: what VoiceOver does on "activate". False when the element has no press action.
    @discardableResult
    func press(_ node: Node) -> Bool {
        Self.bool(node.element, "accessibilityPerformPress")
    }

    /// Sets the element's value, as an assistive technology that types into a field does. False when it takes none.
    @discardableResult
    func setValue(_ text: String, of node: Node) -> Bool {
        let selector = NSSelectorFromString("setAccessibilityValue:")
        guard node.element.responds(to: selector), let imp = node.element.method(for: selector) else { return false }
        unsafeBitCast(imp, to: SetFunction.self)(node.element, selector, text as NSString)
        return true
    }

    /// One line per node, for the failure message: a reader sees what the tree held.
    func dump() -> String {
        nodes().map { "\(String(repeating: " ", count: $0.depth))\($0.typeName) \($0.role)/\($0.subrole) \"\($0.label)\" value \"\($0.value)\" \($0.frame.integral)" }
            .joined(separator: "\n")
    }

    /// The scroll views under the hosting view (the sidebar's list is one).
    func scrollViews() -> [NSScrollView] {
        func find(_ view: NSView) -> [NSScrollView] { ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(find) }
        return find(host)
    }
}
#endif
