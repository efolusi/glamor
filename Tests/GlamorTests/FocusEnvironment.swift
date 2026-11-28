#if os(macOS)
import AppKit
import Testing

/// What a test that moves keyboard focus needs from the machine it runs on. A `Button` takes keyboard focus on macOS only with
/// Keyboard navigation on (System Settings, Keyboard; `AppleKeyboardUIMode` 2): with it off the buttons are not focus targets,
/// `@FocusState` never turns true, and a focus test reads "nothing changed". The hosted runner of the pull request check has it off
/// by default (PR 81, head f82c96e: 13 ring cases read 0 changed pixels, the plain-button control logged no focus, and the scroll walk
/// stayed at offset 0; the same tests pass on a Mac with it on), so the workflow turns it on before `swift test`. A test that needs focus
/// calls `FocusEnvironment.require()` and fails with this reason, once, instead of failing on a pixel count or an offset.
@MainActor
enum FocusEnvironment {
    /// One line for the log: the facts that decide whether focus can move.
    static var report: String {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let keyboard = (CFPreferencesCopyAppValue("AppleKeyboardUIMode" as CFString, kCFPreferencesAnyApplication) as? Int).map(String.init) ?? "unset"
        return "FOCUSENV macOS \(os); fullKeyboardAccess \(NSApplication.shared.isFullKeyboardAccessEnabled); AppleKeyboardUIMode \(keyboard); activationPolicy \(NSApplication.shared.activationPolicy().rawValue)"
    }

    static func require() throws {
        print(report)
        try #require(NSApplication.shared.isFullKeyboardAccessEnabled,
                     "Keyboard navigation is off on this machine, so a Button cannot take keyboard focus and this test cannot move it. Turn it on (System Settings, Keyboard) or, on a CI runner, `defaults write NSGlobalDomain AppleKeyboardUIMode -int 2` before `swift test`. \(report)")
    }
}
#endif
